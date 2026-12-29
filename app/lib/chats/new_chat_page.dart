import 'dart:async';

import 'package:matrix/matrix.dart' show Logs;
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../core/account.dart';
import '../core/accounts.dart';
import '../core/contacts.dart';
import '../core/fuzzy.dart';
import '../core/networks.dart';
import 'avatar.dart';
import '../core/i18n.dart';

/// Neuer Chat oder neue Gruppe: Kontakt wählen, Nummer oder Namen eingeben.
class NewChatPage extends StatefulWidget {
  const NewChatPage({super.key, required this.account});
  final AccountService account;
  @override
  State<NewChatPage> createState() => _NewChatPageState();
}

class _NewChatPageState extends State<NewChatPage> {
  final _query = TextEditingController();
  /// Verbundene Konten mit ihrem Netzwerk.
  List<(String, Account)>? _connected;
  (String, Account)? _from;
  List<Contact>? _contacts;
  List<Contact> _found = const [];
  Map<String, dynamic> _caps = const {};
  Timer? _wait;
  String? _error;
  bool _busy = false;

  /// Ausgewählte Personen, sobald eine Gruppe entsteht.
  List<Contact>? _group;

  Api get _api => widget.account.api;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _query.dispose();
    _wait?.cancel();
    super.dispose();
  }

  Future<void> _start() async {
    final on = await Future.wait(networkStyles.keys.map((n) async {
      try {
        return [for (final a in await _api.accounts(n)) if (a.ok) (n, a)];
      } on ApiException {
        return const <(String, Account)>[];
      }
    }));
    if (!mounted) return;
    final list = [for (final accounts in on) ...accounts];
    setState(() => _connected = list);
    if (list.isNotEmpty) await _pick(list.first);
  }

  Future<void> _pick((String, Account) from) async {
    final (network, own) = from;
    setState(() {
      _from = from;
      _contacts = null;
      _found = const [];
      _group = null;
      _error = null;
    });
    Map<String, dynamic> caps = const {};
    List<Contact> list = const [];
    String? error;
    try {
      caps = await _api.capabilities(network);
      list = await widget.account.contacts.of(network, login: own.id, refresh: true);
    } on ApiException catch (e) {
      // Ohne Kontaktliste bleibt die Eingabe von Nummer oder Name.
      Logs().w('No contact list', e);
      if (caps.isEmpty) error = e.message;
    }
    if (!mounted || _from != from) return;
    setState(() {
      _caps = caps;
      _contacts = list;
      _error = error;
    });
  }

  bool get _canSearch => (_caps['resolve_identifier'] as Map?)?['search'] == true;
  bool get _byName => (_caps['resolve_identifier'] as Map?)?['lookup_username'] == true;
  Map<Object?, Object?>? get _groups => (_caps['group_creation'] as Map?)?['group'] as Map?;
  bool get _canGroup => _groups != null;

  /// So viele andere Personen braucht eine Gruppe mindestens.
  int get _least => switch (_groups?['participants']) { {'min_length': final int n} when n > 0 => n, _ => 1 };

  void _typed(String q) {
    setState(() {});
    _wait?.cancel();
    if (!_canSearch || q.trim().length < 3) return;
    final from = _from!;
    _wait = Timer(const Duration(milliseconds: 500), () async {
      try {
        final r = await _api.searchUsers(from.$1, q.trim(), login: from.$2.id);
        if (mounted && _from == from) setState(() => _found = r);
      } on ApiException catch (e) {
        if (mounted) setState(() => _error = e.message);
      }
    });
  }

  Future<void> _open(Future<String> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final room = await action();
      if (mounted) Navigator.pop(context, room);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.status == 404 ? tr('Nobody was found.') : e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String> _dm(String identifier) => _api.createDm(_from!.$1, identifier, login: _from!.$2.id);

  Future<String> _newGroup(String? name, List<String> people) =>
      _api.createGroup(_from!.$1, name, people, login: _from!.$2.id);

  void _tap(Contact c) {
    final g = _group;
    if (g != null) return setState(() => g.any((x) => x.id == c.id) ? g.removeWhere((x) => x.id == c.id) : g.add(c));
    _open(() async => c.room ?? await _dm(c.id));
  }

  Future<void> _createGroup() async {
    final people = [for (final c in _group!) c.id];
    final rule = _groups?['name'];
    if (rule is Map && rule['allowed'] == false) return _open(() => _newGroup(null, people));
    final needed = rule is! Map || rule['required'] == true;
    final name = TextEditingController();
    final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
              title: Text(tr('Group name')),
              content: TextField(controller: name, autofocus: true),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
                TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('Create'))),
              ],
            ));
    final text = name.text.trim();
    if (ok != true || text.isEmpty && needed) return;
    await _open(() => _newGroup(text.isEmpty ? null : text, people));
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final group = _group;
    final q = _query.text.trim();
    final find = Fuzzy(q);
    final phone = normalPhone(q);
    final list = {
      for (final c in [...?_contacts, ..._found])
        if (q.isEmpty || find.matches(c.name) || (c.phone?.contains(q) ?? false)) c.id: c,
    }.values.toList();
    // Wo die Suche nur eigene Kontakte findet, geht es auch mit dem genauen Benutzernamen.
    final identifier = phone ?? (q.length > 2 && !q.contains(' ') && (!_canSearch || _byName && list.isEmpty) ? q : null);
    return Scaffold(
      appBar: AppBar(title: Text(group == null ? tr('New chat') : tr('New group ({0})', [group.length]))),
      floatingActionButton: group != null && group.length >= _least
          ? FloatingActionButton.extended(
              onPressed: _createGroup, label: Text(tr('Next')), icon: const Icon(Icons.arrow_forward))
          : null,
      body: _connected == null
          ? const Center(child: CircularProgressIndicator())
          : _connected!.isEmpty
              ? Center(
                  child: Padding(
                      padding: EdgeInsets.all(32),
                      child: Text(tr('First connect a network under “Networks”.'), textAlign: TextAlign.center)))
              : Column(children: [
                  SizedBox(
                      height: 52,
                      child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          children: [
                            for (final (n, a) in _connected!)
                              Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                      showCheckmark: false,
                                      label: Text(withAccount(networkStyles[n]!.name,
                                          _connected!.where((c) => c.$1 == n).length > 1 ? a.label : null)),
                                      selected: (n, a) == _from,
                                      onSelected: (_) => _pick((n, a)))),
                          ])),
                  Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                      child: TextField(
                          controller: _query,
                          onChanged: _typed,
                          decoration: InputDecoration(
                              isDense: true,
                              prefixIcon: Icon(Icons.search),
                              labelText: tr('Name or number'),
                              helperText: tr('Numbers with country code, for example +49')))),
                  if (_busy) const LinearProgressIndicator(),
                  if (_error != null)
                    Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(_error!, style: TextStyle(color: t.colorScheme.error))),
                  Expanded(
                      child: _contacts == null
                          ? const Center(child: CircularProgressIndicator())
                          : ListView(padding: const EdgeInsets.only(bottom: 88), children: [
                              if (_canGroup && group == null)
                                ListTile(
                                    leading: const CircleAvatar(child: Icon(Icons.group_add_outlined)),
                                    title: Text(tr('New group')),
                                    onTap: () => setState(() => _group = [])),
                              if (identifier != null && group == null && !list.any((c) => c.phone == identifier))
                                ListTile(
                                    leading: const CircleAvatar(child: Icon(Icons.person_add_alt)),
                                    title: Text(tr('Chat with {0}', [identifier])),
                                    onTap: () => _open(() => _dm(identifier))),
                              for (final c in list)
                                ListTile(
                                    leading: A11Avatar(
                                        client: widget.account.client, name: c.name, uri: c.avatar, size: 44),
                                    title: Text(c.name),
                                    subtitle: switch (c.phone ?? c.username) { final s? => Text(s), _ => null },
                                    trailing: group == null
                                        ? null
                                        : Checkbox(value: group.any((x) => x.id == c.id), onChanged: (_) => _tap(c)),
                                    onTap: () => _tap(c)),
                              if (list.isEmpty && identifier == null)
                                Padding(
                                    padding: EdgeInsets.all(16),
                                    child: Text(tr('No contact found. You can also enter a number.'))),
                            ])),
                ]),
    );
  }
}
