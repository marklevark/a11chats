import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'connect_page.dart';
import 'settings_page.dart';
import 'theme.dart';

class Network {
  const Network(this.id, this.name, this.icon, this.color, this.appFlows, this.webFlows, this.hint);
  final String id, name, hint;
  final IconData icon;
  final Color color;

  /// Anmeldewege in bevorzugter Reihenfolge.
  final List<String> appFlows, webFlows;
  List<String> get preferred => kIsWeb ? webFlows : appFlows;
}

const networks = [
  Network('whatsapp', 'WhatsApp', Icons.phone_in_talk_outlined, Color(0xFF3F7D5B), ['phone', 'qr'], ['qr', 'phone'],
      kIsWeb ? 'In WhatsApp unter „Verknüpfte Geräte“ den QR-Code scannen.' : 'Mit deiner Telefonnummer verbinden.'),
  Network('signal', 'Signal', Icons.lock_outline, Color(0xFF4A64B0), ['qr'], ['qr'],
      kIsWeb ? 'In Signal unter „Gekoppelte Geräte“ den QR-Code scannen.' : 'Am einfachsten in der Web-App am PC verbinden.'),
  Network('gmessages', 'SMS und RCS', Icons.sms_outlined, Color(0xFF8A6A1F), ['google', 'qr'], ['qr', 'google'],
      'Über Google Messages auf deinem Handy.'),
  Network('instagram', 'Instagram', Icons.photo_camera_outlined, Color(0xFF9B4468), ['instagram-password', 'android'],
      ['instagram-password', 'android'], 'Mit Benutzername und Passwort.'),
  Network('linkedin', 'LinkedIn', Icons.work_outline, Color(0xFF3B6E84), ['password'], ['password'],
      'Mit E-Mail und Passwort.'),
];

class NetworksPage extends StatefulWidget {
  const NetworksPage({super.key, required this.api, required this.theme, required this.onLogout});
  final Api api;
  final ThemeSettings theme;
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

  Future<void> _load() => Future.wait(networks.map((n) async {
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

  Future<void> _connect(Network n) async {
    final done = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => ConnectPage(api: widget.api, network: n)));
    if (done == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${n.name} ist verbunden.')));
    }
    await _load();
  }

  Future<void> _disconnect(Network n, Account a) async {
    final yes = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
              title: Text('${n.name} trennen?'),
              content: const Text('Neue Nachrichten kommen dann nicht mehr in a11chats an.'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Abbrechen')),
                TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Trennen')),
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

  Widget _tile(Network n) {
    final t = Theme.of(context);
    final accounts = _accounts[n.id];
    final account = accounts?.firstOrNull;
    final error = _errors[n.id];
    final status = error ??
        (accounts == null
            ? 'Wird geprüft …'
            : account == null
                ? n.hint
                : account.ok
                    ? 'Verbunden${account.name.isEmpty ? '' : ' als ${account.name}'}'
                    : 'Verbindung unterbrochen. Bitte neu verbinden.');
    final bad = error != null || (account != null && !account.ok);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(children: [
        Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: n.color, borderRadius: BorderRadius.circular(12)),
            child: Icon(n.icon, color: Colors.white)),
        const SizedBox(width: 16),
        Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(n.name, style: t.textTheme.titleMedium),
          Text(status,
              style: t.textTheme.bodyMedium?.copyWith(color: bad ? t.colorScheme.error : t.colorScheme.onSurfaceVariant)),
        ])),
        const SizedBox(width: 12),
        if (accounts != null && (account == null || !account.ok))
          FilledButton.tonal(onPressed: () => _connect(n), child: const Text('Verbinden'))
        else if (account != null)
          TextButton(onPressed: () => _disconnect(n, account), child: const Text('Trennen'))
        else if (error != null)
          IconButton(tooltip: 'Erneut versuchen', onPressed: _load, icon: const Icon(Icons.refresh)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Netzwerke'), actions: [
          IconButton(
              tooltip: 'Einstellungen',
              icon: const Icon(Icons.tune),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => SettingsPage(api: widget.api, theme: widget.theme, onLogout: widget.onLogout)))),
          const SizedBox(width: 8),
        ]),
        body: RefreshIndicator(
          onRefresh: _load,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView(children: [for (final n in networks) _tile(n)]),
            ),
          ),
        ),
      );
}
