import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'core/i18n.dart';

/// Welche Discord-Server ihre Kanäle in die Chatliste bringen. Direktnachrichten kommen immer.
class ServersPage extends StatefulWidget {
  const ServersPage({super.key, required this.api, required this.login});
  final Api api;

  /// Das Discord-Konto, um dessen Server es geht.
  final String login;
  @override
  State<ServersPage> createState() => _ServersPageState();
}

class _ServersPageState extends State<ServersPage> {
  List<Guild>? _guilds;
  String? _error;
  final _busy = <String>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await widget.api.guilds(login: widget.login);
      if (!mounted) return;
      setState(() {
        _guilds = list;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _set(Guild g, bool on) async {
    if (!on && !await _sure(g)) return;
    if (!mounted) return;
    setState(() => _busy.add(g.id));
    try {
      await widget.api.setGuild(g, on, login: widget.login);
      await _load();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
    if (mounted) setState(() => _busy.remove(g.id));
  }

  Future<bool> _sure(Guild g) async =>
      await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
                title: Text(tr('Remove {0}?', [g.name])),
                content: Text(tr('Its channels disappear from A11Chats. Nothing changes on Discord.')),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
                  TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('Remove'))),
                ],
              )) ??
      false;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final guilds = _guilds;
    Widget note(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: Text(text, style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant)));
    return Scaffold(
      appBar: AppBar(title: Text(tr('Discord servers'))),
      body: RefreshIndicator(
        onRefresh: _load,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(children: [
              note(tr('Direct messages always arrive. Channels only appear for the servers you turn on here. Start with a few, large servers bring a lot of chats.')),
              if (_error != null) ...[
                note(_error!),
                Center(child: TextButton(onPressed: _load, child: Text(tr('Try again')))),
              ] else if (guilds == null)
                const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
              else if (guilds.isEmpty)
                note(tr('You aren\'t on any server.')),
              if (_error == null)
                for (final g in guilds ?? const <Guild>[])
                  SwitchListTile(
                      // Das Bild käme direkt von Discord, darum nur der Anfangsbuchstabe.
                      secondary: CircleAvatar(child: Text(g.name.isEmpty ? '?' : g.name.characters.first.toUpperCase())),
                      title: Text(g.name),
                      value: g.on,
                      onChanged: _busy.contains(g.id) ? null : (on) => _set(g, on)),
            ]),
          ),
        ),
      ),
    );
  }
}
