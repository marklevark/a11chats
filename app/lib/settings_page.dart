import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart' show Logs;

import 'core/account.dart';
import 'core/device.dart';
import 'core/networks.dart';
import 'core/store.dart';
import 'planned_page.dart';
import 'theme.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.account, required this.theme});
  final AccountService account;
  final ThemeSettings theme;
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _busy = false;

  Store get _store => widget.account.store;

  void _say(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _try(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (e, s) {
      Logs().e('Einstellung fehlgeschlagen', e, s);
      _say('Das hat nicht geklappt. Bitte erneut versuchen.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _syncContacts() => _try(() async {
        if (!await Device.instance.askContacts()) return _say('Bitte den Zugriff auf Kontakte erlauben.');
        final list = await widget.account.contacts.direct();
        final n = await Device.instance.syncContacts([
          for (final c in list)
            {'room': c.room, 'name': c.name, 'phone': c.phone, 'network': networkStyles[c.network]!.name},
        ]);
        _say('$n Kontakte stehen jetzt im Telefonbuch.');
      });

  Future<void> _notifications() => _try(() async {
        final ok = await Device.instance.askNotifications();
        if (!ok) return _say('Benachrichtigungen sind für a11chats gesperrt. Bitte in den Geräteeinstellungen erlauben.');
        if (!await Device.instance.batteryExempt()) await Device.instance.askBatteryExempt();
        _say('Benachrichtigungen sind eingeschaltet.');
      });

  Future<void> _secret(String title, String hint, String value, Future<void> Function(String) save) async {
    final input = TextEditingController(text: value);
    final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
              title: Text(title),
              content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(hint),
                const SizedBox(height: 16),
                TextField(
                    controller: input,
                    obscureText: true,
                    autocorrect: false,
                    decoration: const InputDecoration(labelText: 'Schlüssel')),
              ]),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Abbrechen')),
                TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Speichern')),
              ],
            ));
    if (ok == true) await _try(() => save(input.text));
  }

  String _describe(Rule r) {
    final who = r.network.isEmpty ? 'Jede Nachricht' : 'Nachrichten über ${networkStyles[r.network]?.name}';
    final what = r.text.isEmpty ? '' : ' mit „${r.text}“';
    return '$who$what: ${switch (r.action) { 'archive' => 'Chat archivieren', 'mute' => 'Chat stummschalten', _ => 'Label „${r.label}“ setzen' }}';
  }

  Future<void> _addRule() async {
    final r = await showDialog<Rule>(context: context, builder: (_) => const _RuleDialog());
    if (r != null) await _try(() => _store.addRule(r));
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final theme = widget.theme;
    Widget title(String s) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 28, 20, 8),
        child: Text(s, style: t.textTheme.titleSmall?.copyWith(color: t.colorScheme.primary)));
    Widget chips(String label, List<Widget> children) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: t.textTheme.bodyLarge),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: children),
        ]));
    Widget chip(String label, bool on, VoidCallback tap, [Color? color]) => ChoiceChip(
        avatar: color == null ? null : CircleAvatar(backgroundColor: color),
        showCheckmark: false,
        label: Text(label),
        selected: on,
        onSelected: (_) => tap());
    final dark = t.brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(
          title: const Text('Einstellungen'),
          bottom: _busy
              ? const PreferredSize(preferredSize: Size.fromHeight(3), child: LinearProgressIndicator(minHeight: 3))
              : null),
      body: ListenableBuilder(
        listenable: Listenable.merge([theme, _store]),
        builder: (context, _) => Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(children: [
              ListTile(
                  leading: const Icon(Icons.schedule_send_outlined),
                  title: const Text('Geplante Nachrichten'),
                  onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => PlannedPage(account: widget.account)))),
              ListTile(
                  leading: const Icon(Icons.notifications_outlined),
                  title: const Text('Benachrichtigungen einschalten'),
                  subtitle: Text(kIsWeb ? 'Solange a11chats im Browser geöffnet ist' : 'Auch wenn die App geschlossen ist'),
                  onTap: _notifications),
              if (Device.android) ...[
                ListTile(
                    leading: const Icon(Icons.contacts_outlined),
                    title: const Text('Kontakte ins Telefonbuch übertragen'),
                    subtitle: const Text('Alle Personen, mit denen du einen Chat hast'),
                    onTap: _syncContacts),
                ListTile(
                    leading: const Icon(Icons.person_remove_outlined),
                    title: const Text('Übertragene Kontakte entfernen'),
                    subtitle: const Text('Deine eigenen Kontakte bleiben unverändert'),
                    onTap: () => _try(() async {
                          if (!await Device.instance.askContacts()) return;
                          await Device.instance.removeContacts();
                          _say('Die übertragenen Kontakte sind entfernt.');
                        })),
              ],
              title('Darstellung'),
              chips('Modus', [
                for (final (look, label) in const [
                  (Look.system, 'Wie das Gerät'),
                  (Look.light, 'Hell'),
                  (Look.dark, 'Dunkel'),
                  (Look.black, 'Schwarz'),
                ])
                  chip(label, theme.look == look, () => theme.update(look: look)),
              ]),
              chips('Akzentfarbe', [
                for (final MapEntry(key: name, value: color) in accents.entries)
                  chip(name, theme.accent == name, () => theme.update(accent: name), color),
              ]),
              chips('Eigene Sprechblasen', [
                for (final MapEntry(key: name, value: c) in bubbleColors.entries)
                  chip(name, theme.bubble == name, () => theme.update(bubble: name),
                      c == null ? accents[theme.accent]! : (dark ? c.$2 : c.$1)),
              ]),
              chips('Form der Sprechblasen', [
                for (final (shape, label) in const [
                  (BubbleShape.round, 'Rund'),
                  (BubbleShape.soft, 'Weich'),
                  (BubbleShape.square, 'Kantig'),
                ])
                  chip(label, theme.shape == shape, () => theme.update(shape: shape)),
              ]),
              chips('Chat-Hintergrund', [
                for (final MapEntry(key: name, value: c) in backgrounds.entries)
                  chip(name, theme.background == name, () => theme.update(background: name), dark ? c.$2 : c.$1),
              ]),
              SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                  title: const Text('Muster im Hintergrund'),
                  value: theme.pattern,
                  onChanged: (v) => theme.update(pattern: v)),
              SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                  title: const Text('Kompakte Chatliste'),
                  value: theme.dense,
                  onChanged: (v) => theme.update(dense: v)),
              Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: Text('Schriftgröße', style: t.textTheme.bodyLarge)),
              Slider(
                  value: theme.textScale,
                  min: 0.8,
                  max: 1.6,
                  divisions: 8,
                  label: '${(theme.textScale * 100).round()} %',
                  onChanged: (v) => theme.update(textScale: v)),
              title('KI und Sticker'),
              ListTile(
                  leading: const Icon(Icons.auto_awesome_outlined),
                  title: const Text('Groq-Schlüssel'),
                  subtitle: Text(_store.groqKey.isEmpty
                      ? 'Für Sprachnachrichten als Text, Zusammenfassungen und Antwortvorschläge'
                      : 'Hinterlegt'),
                  onTap: () => _secret(
                      'Groq-Schlüssel',
                      'Audio und Text gehen nur dann an Groq, wenn du es antippst oder für einen Chat einschaltest. '
                          'Prüfe in deinem Groq-Konto unter „Data Controls“, ob die Speicherung ausgeschaltet ist.',
                      _store.groqKey,
                      _store.setGroqKey)),
              ListTile(
                  leading: const Icon(Icons.gif_box_outlined),
                  title: const Text('Giphy-Schlüssel'),
                  subtitle: Text(_store.giphyKey.isEmpty ? 'Für die GIF-Suche, freiwillig' : 'Hinterlegt'),
                  onTap: () => _secret('Giphy-Schlüssel', 'Deine Suchwörter gehen beim Suchen an Giphy.',
                      _store.giphyKey, _store.setGiphyKey)),
              title('Automatische Regeln'),
              for (final r in _store.rules)
                ListTile(
                    title: Text(_describe(r)),
                    trailing: IconButton(
                        tooltip: 'Regel löschen',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _try(() => _store.removeRule(r)))),
              ListTile(leading: const Icon(Icons.add), title: const Text('Regel hinzufügen'), onTap: _addRule),
              title('Konto'),
              ListTile(
                  leading: const Icon(Icons.logout),
                  title: const Text('Abmelden'),
                  subtitle: Text(widget.account.api.session.userId),
                  onTap: widget.account.logout),
              const SizedBox(height: 32),
            ]),
          ),
        ),
      ),
    );
  }
}

class _RuleDialog extends StatefulWidget {
  const _RuleDialog();
  @override
  State<_RuleDialog> createState() => _RuleDialogState();
}

class _RuleDialogState extends State<_RuleDialog> {
  final _text = TextEditingController(), _label = TextEditingController();
  String _network = '', _action = 'label';

  @override
  void dispose() {
    _text.dispose();
    _label.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ok = _action != 'label' || _label.text.trim().isNotEmpty;
    return AlertDialog(
      title: const Text('Neue Regel'),
      scrollable: true,
      content: Column(mainAxisSize: MainAxisSize.min, spacing: 16, children: [
        TextField(controller: _text, decoration: const InputDecoration(labelText: 'Nachricht enthält (leer: jede)')),
        DropdownMenu<String>(
            label: const Text('Netzwerk'),
            expandedInsets: EdgeInsets.zero,
            initialSelection: _network,
            onSelected: (v) => setState(() => _network = v ?? ''),
            dropdownMenuEntries: [
              const DropdownMenuEntry(value: '', label: 'Alle'),
              for (final n in networkStyles.values) DropdownMenuEntry(value: n.id, label: n.name),
            ]),
        DropdownMenu<String>(
            label: const Text('Dann'),
            expandedInsets: EdgeInsets.zero,
            initialSelection: _action,
            onSelected: (v) => setState(() => _action = v ?? 'label'),
            dropdownMenuEntries: const [
              DropdownMenuEntry(value: 'label', label: 'Label setzen'),
              DropdownMenuEntry(value: 'archive', label: 'Chat archivieren'),
              DropdownMenuEntry(value: 'mute', label: 'Chat stummschalten'),
            ]),
        if (_action == 'label')
          TextField(
              controller: _label,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'Label')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Abbrechen')),
        TextButton(
            onPressed: ok
                ? () => Navigator.pop(context,
                    Rule(text: _text.text.trim(), network: _network, action: _action, label: _label.text.trim()))
                : null,
            child: const Text('Speichern')),
      ],
    );
  }
}
