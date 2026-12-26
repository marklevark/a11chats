import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart' show Logs;

import 'core/account.dart';
import 'core/device.dart';
import 'core/networks.dart';
import 'core/store.dart';
import 'planned_page.dart';
import 'theme.dart';
import 'core/i18n.dart';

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
      Logs().e('Setting failed', e, s);
      _say(tr('That didn\'t work. Please try again.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _syncContacts() => _try(() async {
        if (!await Device.instance.askContacts()) return _say(tr('Please allow access to your contacts.'));
        final list = await widget.account.contacts.direct();
        final n = await Device.instance.syncContacts([
          for (final c in list)
            {'room': c.room, 'name': c.name, 'phone': c.phone, 'network': networkStyles[c.network]!.name},
        ]);
        _say(tr('{0} contacts are now in your address book.', [n]));
      });

  Future<void> _notifications() => _try(() async {
        final ok = await Device.instance.askNotifications();
        if (!ok) return _say(tr('Notifications are blocked for a11chats. Please allow them in your device settings.'));
        if (!await Device.instance.batteryExempt()) await Device.instance.askBatteryExempt();
        _say(tr('Notifications are on.'));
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
                    decoration: InputDecoration(labelText: tr('Key'))),
              ]),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
                TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('Save'))),
              ],
            ));
    if (ok == true) await _try(() => save(input.text));
  }

  String _describe(Rule r) {
    final who = r.network.isEmpty ? tr('Any message') : tr('Messages from {0}', [networkStyles[r.network]?.name]);
    final what = r.text.isEmpty ? who : tr('{0} containing “{1}”', [who, r.text]);
    final then = switch (r.action) {
      'archive' => tr('Archive chat'),
      'mute' => tr('Mute chat'),
      _ => tr('Add label “{0}”', [r.label]),
    };
    return '$what: $then';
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
          title: Text(tr('Settings')),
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
                  title: Text(tr('Scheduled messages')),
                  onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => PlannedPage(account: widget.account)))),
              ListTile(
                  leading: const Icon(Icons.notifications_outlined),
                  title: Text(tr('Turn on notifications')),
                  subtitle: Text(kIsWeb ? tr('While a11chats is open in the browser') : tr('Even when the app is closed')),
                  onTap: _notifications),
              if (Device.android) ...[
                ListTile(
                    leading: const Icon(Icons.contacts_outlined),
                    title: Text(tr('Copy contacts to the address book')),
                    subtitle: Text(tr('Everyone you have a chat with')),
                    onTap: _syncContacts),
                ListTile(
                    leading: const Icon(Icons.person_remove_outlined),
                    title: Text(tr('Remove copied contacts')),
                    subtitle: Text(tr('Your own contacts stay unchanged')),
                    onTap: () => _try(() async {
                          if (!await Device.instance.askContacts()) return;
                          await Device.instance.removeContacts();
                          _say(tr('The copied contacts have been removed.'));
                        })),
              ],
              title(tr('Appearance')),
              chips(tr('Language'), [
                for (final MapEntry(key: code, value: l) in languages.entries)
                  chip(l.$1, language == code, () => theme.update(language: code)),
              ]),
              chips(tr('Mode'), [
                for (final (look, label) in [
                  (Look.system, tr('Same as device')),
                  (Look.light, tr('Light')),
                  (Look.dark, tr('Dark')),
                  (Look.black, tr('Black')),
                ])
                  chip(label, theme.look == look, () => theme.update(look: look)),
              ]),
              chips(tr('Accent color'), [
                for (final MapEntry(key: name, value: color) in accents.entries)
                  chip(tr(name), theme.accent == name, () => theme.update(accent: name), color),
              ]),
              chips(tr('Your message bubbles'), [
                for (final MapEntry(key: name, value: c) in bubbleColors.entries)
                  chip(tr(name), theme.bubble == name, () => theme.update(bubble: name),
                      c == null ? accents[theme.accent]! : (dark ? c.$2 : c.$1)),
              ]),
              chips(tr('Bubble shape'), [
                for (final (shape, label) in [
                  (BubbleShape.round, tr('Round')),
                  (BubbleShape.soft, tr('Soft')),
                  (BubbleShape.square, tr('Square')),
                ])
                  chip(label, theme.shape == shape, () => theme.update(shape: shape)),
              ]),
              chips(tr('Chat background'), [
                for (final MapEntry(key: name, value: c) in backgrounds.entries)
                  chip(tr(name), theme.background == name, () => theme.update(background: name), dark ? c.$2 : c.$1),
              ]),
              SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                  title: Text(tr('Background pattern')),
                  value: theme.pattern,
                  onChanged: (v) => theme.update(pattern: v)),
              SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                  title: Text(tr('Compact chat list')),
                  value: theme.dense,
                  onChanged: (v) => theme.update(dense: v)),
              Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: Text(tr('Text size'), style: t.textTheme.bodyLarge)),
              Slider(
                  value: theme.textScale,
                  min: 0.8,
                  max: 1.6,
                  divisions: 8,
                  label: '${(theme.textScale * 100).round()} %',
                  onChanged: (v) => theme.update(textScale: v)),
              title(tr('AI and stickers')),
              ListTile(
                  leading: const Icon(Icons.auto_awesome_outlined),
                  title: Text(tr('Groq key')),
                  subtitle: Text(_store.groqKey.isEmpty
                      ? tr('For voice messages as text, summaries and suggested replies')
                      : tr('Saved')),
                  onTap: () => _secret(
                      tr('Groq key'),
                      tr('Audio and text are only sent to Groq when you tap for it or turn it on for a chat. Check in your Groq account under “Data Controls” that storage is turned off.'),
                      _store.groqKey,
                      _store.setGroqKey)),
              ListTile(
                  leading: const Icon(Icons.gif_box_outlined),
                  title: Text(tr('Giphy key')),
                  subtitle: Text(_store.giphyKey.isEmpty ? tr('For GIF search, optional') : tr('Saved')),
                  onTap: () => _secret(tr('Giphy key'), tr('Your search terms are sent to Giphy when you search.'),
                      _store.giphyKey, _store.setGiphyKey)),
              title(tr('Automatic rules')),
              for (final r in _store.rules)
                ListTile(
                    title: Text(_describe(r)),
                    trailing: IconButton(
                        tooltip: tr('Delete rule'),
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _try(() => _store.removeRule(r)))),
              ListTile(leading: const Icon(Icons.add), title: Text(tr('Add rule')), onTap: _addRule),
              title(tr('Account')),
              ListTile(
                  leading: const Icon(Icons.logout),
                  title: Text(tr('Sign out')),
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
      title: Text(tr('New rule')),
      scrollable: true,
      content: Column(mainAxisSize: MainAxisSize.min, spacing: 16, children: [
        TextField(controller: _text, decoration: InputDecoration(labelText: tr('Message contains (empty: any)'))),
        DropdownMenu<String>(
            label: Text(tr('Network')),
            expandedInsets: EdgeInsets.zero,
            initialSelection: _network,
            onSelected: (v) => setState(() => _network = v ?? ''),
            dropdownMenuEntries: [
              DropdownMenuEntry(value: '', label: tr('All')),
              for (final n in networkStyles.values) DropdownMenuEntry(value: n.id, label: n.name),
            ]),
        DropdownMenu<String>(
            label: Text(tr('Then')),
            expandedInsets: EdgeInsets.zero,
            initialSelection: _action,
            onSelected: (v) => setState(() => _action = v ?? 'label'),
            dropdownMenuEntries: [
              DropdownMenuEntry(value: 'label', label: tr('Add label')),
              DropdownMenuEntry(value: 'archive', label: tr('Archive chat')),
              DropdownMenuEntry(value: 'mute', label: tr('Mute chat')),
            ]),
        if (_action == 'label')
          TextField(
              controller: _label,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(labelText: tr('Label'))),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancel'))),
        TextButton(
            onPressed: ok
                ? () => Navigator.pop(context,
                    Rule(text: _text.text.trim(), network: _network, action: _action, label: _label.text.trim()))
                : null,
            child: Text(tr('Save'))),
      ],
    );
  }
}
