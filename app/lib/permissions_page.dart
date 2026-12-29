import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/device.dart';
import 'core/i18n.dart';
import 'parts.dart';

/// Erklärt jede Berechtigung, bevor Android danach fragt. Kommt nach der ersten
/// Anmeldung von selbst und steht danach in den Einstellungen.
class PermissionsPage extends StatefulWidget {
  const PermissionsPage({super.key, this.welcome = false});

  /// Beim ersten Mal steht unten ein Knopf, um weiterzugehen.
  final bool welcome;

  static const _seen = 'permissionsSeen';

  /// [settled] ist fertig, sobald feststeht, ob Push über Google genutzt wird.
  static Future<void> showOnce(BuildContext context, [Future<void>? settled]) async {
    if (!Device.android) return;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_seen) ?? false) return;
    await settled?.timeout(const Duration(seconds: 8), onTimeout: () {});
    final have = await Device.instance.permissions();
    if (!context.mounted) return;
    if (have.values.any((v) => !v)) {
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PermissionsPage(welcome: true)));
    }
    await prefs.setBool(_seen, true);
  }

  @override
  State<PermissionsPage> createState() => _PermissionsPageState();
}

class _PermissionsPageState extends State<PermissionsPage> with WidgetsBindingObserver {
  Map<String, bool>? _have;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Aus den Systemeinstellungen zurück kann sich der Stand geändert haben.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final have = await Device.instance.permissions();
    if (mounted) setState(() => _have = have);
  }

  Future<void> _allow(String id) async {
    final d = Device.instance;
    if (id == 'battery') {
      await d.askBatteryExempt();
    } else {
      final ok = await switch (id) {
        'notifications' => d.askNotifications(),
        'contacts' => d.askContacts(),
        'camera' => d.askCamera(),
        'location' => d.askLocation(),
        _ => d.askMicrophone(),
      };
      // Nach zwei Absagen fragt Android nicht mehr, dann bleiben nur die Systemeinstellungen.
      if (!ok && _denied.contains(id)) await d.openSettings(notifications: id == 'notifications');
      if (!ok) _denied.add(id);
    }
    await _load();
  }

  final _denied = <String>{};

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final have = _have;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Permissions')), automaticallyImplyLeading: !widget.welcome),
      bottomNavigationBar: widget.welcome
          ? SafeArea(
              child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: FilledButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(have != null && have.values.every((v) => v) ? tr('Done') : tr('Continue')))))
          : null,
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(padding: const EdgeInsets.symmetric(vertical: 8), children: [
            Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Text(tr('A11Chats works without them too, but then the function named here is missing. You can change everything later.'),
                    style: t.textTheme.bodyLarge)),
            for (final (id, icon, title, why) in [
              ('notifications', Icons.notifications_outlined, tr('Notifications'), tr('So you see new messages when the app is closed.')),
              ('battery', Icons.battery_saver_outlined, tr('Run in the background'),
                  tr('A11Chats connects directly to your server, without a push service from Google. Without this, Android cuts the connection and messages arrive late.')),
              ('contacts', Icons.contacts_outlined, tr('Contacts'),
                  tr('To copy your chat contacts to the address book when you tap for it, and to start calls in WhatsApp, Signal or Telegram. Your address book is not uploaded.')),
              ('microphone', Icons.mic_none_outlined, tr('Microphone'), tr('To record voice messages and videos with sound. It is only on while you record.')),
              ('camera', Icons.photo_camera_outlined, tr('Camera'), tr('To take photos and videos for a chat. It is only on while you see its picture.')),
              ('location', Icons.location_on_outlined, tr('Location'),
                  tr('To send where you are when you tap “Location” in a chat. Never in the background.')),
            ])
              // Mit Push über Google braucht es keine Ausnahme vom Akkusparen.
              if (id != 'battery' || have == null || have.containsKey(id))
                Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Icon(icon, color: t.colorScheme.primary),
                      const SizedBox(width: 16),
                      Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 4, children: [
                        Text(title, style: t.textTheme.titleMediumStrong),
                        Text(why, style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant)),
                      ])),
                      const SizedBox(width: 12),
                      if (have?[id] ?? false)
                        Padding(
                            padding: const EdgeInsets.all(10),
                            child: Icon(Icons.check_circle, color: t.colorScheme.primary, semanticLabel: tr('Allowed')))
                      else
                        FilledButton.tonal(onPressed: have == null ? null : () => _allow(id), child: Text(tr('Allow'))),
                    ])),
          ]),
        ),
      ),
    );
  }
}
