import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'connect_page.dart';
import 'core/i18n.dart';
import 'core/networks.dart';

class NetworksPage extends StatefulWidget {
  const NetworksPage({super.key, required this.api, required this.onLogout});
  final Api api;
  final VoidCallback onLogout;
  @override
  State<NetworksPage> createState() => _NetworksPageState();
}

class _NetworksPageState extends State<NetworksPage> {
  final _accounts = <String, List<Account>>{};
  final _errors = <String, String>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() => Future.wait(networkStyles.values.map((n) async {
        try {
          final a = await widget.api.accounts(n.id);
          if (!mounted) return;
          setState(() {
            _accounts[n.id] = a;
            _errors.remove(n.id);
          });
        } on ApiException catch (e) {
          if (!mounted) return;
          if (e.status == 401) return widget.onLogout();
          setState(() => _errors[n.id] = e.message);
        }
      }));

  Future<void> _connect(NetworkStyle n) async {
    final done = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => ConnectPage(api: widget.api, network: n)));
    if (done == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('{0} is connected.', [n.name]))));
    }
    await _load();
  }

  Future<void> _disconnect(NetworkStyle n, Account a) async {
    final yes = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
              title: Text(tr('Disconnect {0}?', [n.name])),
              content: Text(tr(
                  'New messages will no longer arrive in a11chats. Chats from this network are removed here. They stay on your phone.')),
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
    await _load();
  }

  Widget _tile(NetworkStyle n) {
    final t = Theme.of(context);
    final accounts = _accounts[n.id];
    final account = accounts?.firstOrNull;
    final error = _errors[n.id];
    final status = error ??
        (accounts == null
            ? tr('Checking …')
            : account == null
                ? n.hint
                : account.ok
                    ? (account.name.isEmpty ? tr('Connected') : tr('Connected as {0}', [account.name]))
                    : tr('Connection lost. Please connect again.'));
    final bad = error != null || (account != null && !account.ok);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(children: [
        Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: t.colorScheme.outlineVariant)),
            child: NetworkLogo(n, size: 26)),
        const SizedBox(width: 16),
        Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(n.name, style: t.textTheme.titleMedium),
          Text(status,
              style: t.textTheme.bodyMedium?.copyWith(color: bad ? t.colorScheme.error : t.colorScheme.onSurfaceVariant)),
        ])),
        const SizedBox(width: 12),
        if (accounts != null && (account == null || !account.ok))
          FilledButton.tonal(onPressed: () => _connect(n), child: Text(tr('Connect')))
        else if (account != null)
          TextButton(onPressed: () => _disconnect(n, account), child: Text(tr('Disconnect')))
        else if (error != null)
          IconButton(tooltip: tr('Retry'), onPressed: _load, icon: const Icon(Icons.refresh)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(tr('Networks'))),
        body: RefreshIndicator(
          onRefresh: _load,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView(children: [for (final n in networkStyles.values) _tile(n)]),
            ),
          ),
        ),
      );
}
