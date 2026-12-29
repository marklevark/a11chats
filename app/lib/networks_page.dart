import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'connect_page.dart';
import 'core/health.dart';
import 'core/i18n.dart';
import 'core/imports.dart';
import 'core/networks.dart';
import 'parts.dart';
import 'servers_page.dart';

class NetworksPage extends StatefulWidget {
  const NetworksPage(
      {super.key, required this.api, required this.onLogout, required this.chatsLeft, required this.changes, this.imports, this.health, this.active = true});
  final Api api;
  final VoidCallback onLogout;

  /// Wie viele Chats eines Netzwerks noch da sind, und wann sich das geändert haben kann.
  final int Function(String network) chatsLeft;
  final Stream<void> changes;

  /// Welche Netzwerke gerade alte Nachrichten laden.
  final Imports? imports;

  /// Erfährt den Stand gleich mit, für den Hinweis über der Chatliste.
  final Health? health;

  /// Ist die Seite gerade zu sehen? Sonst reicht seltenes Nachsehen, Ausfälle melden die Bridges selbst.
  final bool active;
  @override
  State<NetworksPage> createState() => _NetworksPageState();
}

class _NetworksPageState extends State<NetworksPage> with WidgetsBindingObserver {
  final _accounts = <String, List<Account>>{};
  final _errors = <String, String>{};

  /// Netzwerke, die der Server noch nicht kennt oder nicht eingeschaltet hat, mit dem, was zu tun ist.
  final _off = <String, String>{};

  /// Übrige Chats getrennter Netzwerke. Wer zu früh neu verbindet, bekommt für diese Chats
  /// keinen alten Verlauf. Geht es zwei Minuten nicht voran, ist das Verbinden trotzdem möglich.
  final _left = <String, int>{};
  final _stalled = <String>{};
  final _timers = <String, Timer>{};
  late final StreamSubscription<void> _changes;

  @override
  void initState() {
    super.initState();
    widget.imports?.addListener(_imported);
    _changes = widget.changes.listen((_) => _count());
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  Timer? _again;

  /// So oft wurde schon in kurzem Abstand gefragt.
  int _quick = 0;

  void _restart() {
    _quick = 0;
    _refresh();
  }

  @override
  void didUpdateWidget(NetworksPage old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _restart();
  }

  /// Hält den Stand aktuell, solange die App vorn ist. Beim Verbinden ändert er sich schnell.
  Future<void> _refresh() async {
    _again?.cancel();
    await _load();
    if (!mounted) return;
    _again?.cancel();
    if (WidgetsBinding.instance.lifecycleState case final s? when s != AppLifecycleState.resumed) return;
    final soon = _accounts.values.any((l) => l.any((a) => a.waiting));
    // Antwortet etwa das Handy lange nicht, bringt häufiges Fragen nichts mehr.
    final wait = !widget.active ? const Duration(minutes: 10) : Duration(seconds: soon ? (_quick++ < 30 ? 4 : 30) : 60);
    if (!soon) _quick = 0;
    _again = Timer(wait, _refresh);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _restart();
  }

  @override
  void dispose() {
    widget.imports?.removeListener(_imported);
    WidgetsBinding.instance.removeObserver(this);
    _again?.cancel();
    _changes.cancel();
    for (final t in _timers.values) {
      t.cancel();
    }
    super.dispose();
  }

  void _imported() => mounted ? setState(() {}) : null;

  void _count() {
    if (!mounted) return;
    for (final id in networkStyles.keys) {
      final accounts = _accounts[id];
      if (accounts == null) continue;
      final left = accounts.isEmpty ? widget.chatsLeft(id) : 0;
      if (left == (_left[id] ?? 0)) continue;
      _timers.remove(id)?.cancel();
      setState(() {
        _left[id] = left;
        _stalled.remove(id);
      });
      if (left > 0) {
        _timers[id] = Timer(const Duration(minutes: 2), () => setState(() => _stalled.add(id)));
      }
    }
  }

  Future<void> _load() => Future.wait(networkStyles.values.map((n) async {
        try {
          final a = await widget.api.accounts(n.id);
          if (!mounted) return;
          setState(() {
            _accounts[n.id] = a;
            _errors.remove(n.id);
            _off.remove(n.id);
          });
          _count();
          await widget.health?.report(n.id, a);
        } on ApiException catch (e) {
          if (!mounted) return;
          if (e.status == 401) return widget.onLogout();
          final off = switch (e.status) {
            404 => tr('Your server doesn\'t know this network yet. Update it first.'),
            // Eine laufende Bridge mit Chats ist eher ausgefallen als ausgeschaltet.
            502 when n.optional && widget.chatsLeft(n.id) == 0 =>
              tr('Turned off. To turn it on, run this on the server: {0}', ['scripts/network.sh on ${n.id}']),
            _ => null,
          };
          setState(() {
            _accounts.remove(n.id);
            _errors.remove(n.id);
            _off.remove(n.id);
            off == null ? _errors[n.id] = e.message : _off[n.id] = off;
          });
        }
      }));

  Future<void> _connect(NetworkStyle n) async {
    final done = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => ConnectPage(api: widget.api, network: n)));
    if (done == true) widget.imports?.soon();
    if (done == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('{0} is connected.', [n.name]))));
    }
    _quick = 0;
    await _refresh();
  }

  Future<void> _disconnect(NetworkStyle n, Account a) async {
    final yes = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
              title: Text(tr('Disconnect {0}?', [n.name])),
              content: Text(tr(
                  'New messages will no longer arrive in A11Chats. Chats from this network are removed here. They stay on your phone.')),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
                TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('Disconnect'))),
              ],
            ));
    if (yes != true) return;
    try {
      await widget.api.disconnect(n.id, a);
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
    await _refresh();
  }

  Widget _tile(NetworkStyle n) {
    final t = Theme.of(context);
    final accounts = _accounts[n.id];
    final account = accounts?.firstOrNull;
    final blocked = account?.blocked;
    final error = _errors[n.id];
    final left = _stalled.contains(n.id) ? 0 : _left[n.id] ?? 0;
    final off = _off[n.id];
    final status = error ?? off ??
        (accounts == null
            ? tr('Checking …')
            : account == null
                ? left > 0
                    ? tr('Removing old chats, {0} left. You can connect again after that.', [left])
                    : n.hint
                : account.phoneSilent
                    ? tr('Your phone isn\'t responding. Is it on and online?')
                : account.waiting
                    ? tr('Connecting …')
                : account.ok
                    ? (account.name.isEmpty ? tr('Connected') : tr('Connected as {0}', [account.name]))
                : blocked != null
                    ? n.todo(blocked)
                    : tr('Connection lost. Please connect again.'));
    final loading = account != null && account.ok ? widget.imports?.active[n.id] : null;
    final bad = error != null || (account != null && !account.ok);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(children: [
        Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: t.colorScheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(DesignParts.of(context).expressive ? 16 : 12),
                border: Border.all(color: t.colorScheme.outlineVariant)),
            child: NetworkLogo(n, size: 26)),
        const SizedBox(width: 16),
        Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(n.name, style: t.textTheme.titleMedium),
          Text(status,
              style: t.textTheme.bodyMedium?.copyWith(color: bad ? t.colorScheme.error : t.colorScheme.onSurfaceVariant)),
          if (loading != null) ...[
            const SizedBox(height: 8),
            LinearProgressIndicator(value: loading.fraction, borderRadius: BorderRadius.circular(4)),
            const SizedBox(height: 4),
            Text(loading.long, style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
          ],
          if (n.id == 'discord' && account != null && account.ok && !account.waiting)
            Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                    style: TextButton.styleFrom(padding: EdgeInsets.zero),
                    onPressed: () => Navigator.of(context)
                        .push(MaterialPageRoute<void>(builder: (_) => ServersPage(api: widget.api))),
                    icon: const Icon(Icons.dns_outlined),
                    label: Text(tr('Choose servers')))),
        ])),
        const SizedBox(width: 12),
        if (accounts != null && (account == null || !account.ok && blocked == null))
          FilledButton.tonal(onPressed: left > 0 ? null : () => _connect(n), child: Text(tr('Connect')))
        else if (account != null)
          TextButton(onPressed: () => _disconnect(n, account), child: Text(tr('Disconnect')))
        else if (error != null)
          IconButton(tooltip: tr('Retry'), onPressed: _refresh, icon: const Icon(Icons.refresh)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(tr('Networks'))),
        body: RefreshIndicator(
          onRefresh: _refresh,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView(children: section(context, [for (final n in networkStyles.values) _tile(n)])),
            ),
          ),
        ),
      );
}
