import 'dart:async';

import 'package:matrix/matrix.dart';
import 'package:material_ui/material_ui.dart';

import '../core/account.dart';
import '../core/format.dart';
import '../core/networks.dart';
import '../theme.dart';
import 'avatar.dart';
import 'chat_page.dart';

/// Auswahl und Reihenfolge der Chatliste, getrennt von der Anzeige.
List<Room> filterRooms(Iterable<Room> rooms, {required String filter, String query = ''}) {
  final q = query.trim().toLowerCase();
  final list = rooms.where((r) {
    if (r.membership != Membership.join || r.isSpace || r.isBridgeControl) return false;
    if (q.isNotEmpty) return r.title.toLowerCase().contains(q);
    if (filter == 'archive') return r.archived;
    if (r.archived) return false;
    return switch (filter) {
      'all' => true,
      'unread' => r.isUnread,
      'groups' => r.isGroup,
      _ when filter.startsWith('net:') => r.network?.id == filter.substring(4),
      _ when filter.startsWith('label:') => r.labels.contains(filter.substring(6)),
      _ => true,
    };
  }).toList();
  list.sort((a, b) {
    if (a.isFavourite != b.isFavourite) return a.isFavourite ? -1 : 1;
    return b.latestEventReceivedTime.compareTo(a.latestEventReceivedTime);
  });
  return list;
}

class ChatsPage extends StatefulWidget {
  const ChatsPage({super.key, required this.account, required this.theme, required this.onOpenNetworks});
  final AccountService account;
  final ThemeSettings theme;
  final VoidCallback onOpenNetworks;
  @override
  State<ChatsPage> createState() => _ChatsPageState();
}

class _ChatsPageState extends State<ChatsPage> {
  final _search = TextEditingController();
  late final StreamSubscription<SyncUpdate> _sync;
  String _filter = 'all';
  String? _selected;

  Client get _client => widget.account.client;

  @override
  void initState() {
    super.initState();
    _sync = _client.onSync.stream.listen((_) => mounted ? setState(() {}) : null);
  }

  @override
  void dispose() {
    _sync.cancel();
    _search.dispose();
    super.dispose();
  }

  void _open(Room room, bool wide) {
    if (wide) {
      setState(() => _selected = room.id);
    } else {
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => ChatPage(room: room, theme: widget.theme)));
    }
  }

  Future<void> _do(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Das hat nicht geklappt. Bitte erneut versuchen.')));
      }
    }
    if (mounted) setState(() {});
  }

  Future<void> _menu(Room r) => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (c) {
          Widget item(IconData i, String t, Future<void> Function() f) => ListTile(
              leading: Icon(i),
              title: Text(t),
              onTap: () {
                Navigator.pop(c);
                _do(f);
              });
          return SafeArea(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
            item(Icons.push_pin_outlined, r.isFavourite ? 'Nicht mehr anpinnen' : 'Anpinnen',
                () => r.setFavourite(!r.isFavourite)),
            item(r.isUnread ? Icons.mark_chat_read_outlined : Icons.mark_chat_unread_outlined,
                r.isUnread ? 'Als gelesen markieren' : 'Als ungelesen markieren', () => _toggleRead(r)),
            item(r.muted ? Icons.notifications_outlined : Icons.notifications_off_outlined,
                r.muted ? 'Stummschaltung aufheben' : 'Stummschalten',
                () => r.setPushRuleState(r.muted ? PushRuleState.notify : PushRuleState.dontNotify)),
            item(r.archived ? Icons.unarchive_outlined : Icons.archive_outlined,
                r.archived ? 'Aus dem Archiv holen' : 'Archivieren', () => r.setLowPriority(!r.archived)),
            item(Icons.sell_outlined, 'Labels bearbeiten', () => _editLabels(r)),
          ]));
        },
      );

  Future<void> _toggleRead(Room r) async {
    if (!r.isUnread) return r.markUnread(true);
    if (r.markedUnread) await r.markUnread(false);
    final last = r.lastEvent;
    if (last != null) await r.setReadMarker(EventId(last.eventId), mRead: last.eventId);
  }

  Future<void> _editLabels(Room r) async {
    final known = {for (final x in _client.rooms) ...x.labels};
    final chosen = {...r.labels};
    final input = TextEditingController();
    final ok = await showDialog<bool>(
        context: context,
        builder: (c) => StatefulBuilder(
            builder: (c, update) => AlertDialog(
                  title: const Text('Labels'),
                  content: SingleChildScrollView(
                      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Wrap(spacing: 8, children: [
                      for (final l in {...known, ...chosen}.toList()..sort())
                        FilterChip(
                            label: Text(l),
                            selected: chosen.contains(l),
                            onSelected: (v) => update(() => v ? chosen.add(l) : chosen.remove(l))),
                    ]),
                    TextField(controller: input, decoration: const InputDecoration(labelText: 'Neues Label')),
                  ])),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Abbrechen')),
                    TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Speichern')),
                  ],
                )));
    final added = input.text.trim();
    input.dispose();
    if (ok != true) return;
    if (added.isNotEmpty) chosen.add(added);
    for (final l in chosen.difference(r.labels.toSet())) {
      await r.addTag('$labelPrefix$l');
    }
    for (final l in r.labels.toSet().difference(chosen)) {
      await r.removeTag('$labelPrefix$l');
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= 840;
        final list = _list(wide);
        if (!wide) return list;
        final room = _selected == null ? null : _client.getRoomById(RoomId(_selected!));
        return Row(children: [
          SizedBox(width: 380, child: list),
          const VerticalDivider(width: 1),
          Expanded(
              child: room == null
                  ? const Center(child: Text('Wähle links einen Chat aus.'))
                  : ChatPage(key: ValueKey(room.id), room: room, theme: widget.theme, embedded: true)),
        ]);
      });

  Widget _list(bool wide) {
    final t = Theme.of(context);
    final all = _client.rooms;
    final active = filterRooms(all, filter: 'all');
    final shown = filterRooms(all, filter: _filter, query: _search.text);
    final archived = filterRooms(all, filter: 'archive').length;
    final nets = {for (final r in active) ?r.network}.toList();
    final labels = {for (final r in active) ...r.labels}.toList()..sort();
    final chips = <(String, String)>[
      ('all', 'Alle'),
      ('unread', 'Ungelesen'),
      ('groups', 'Gruppen'),
      for (final n in nets) ('net:${n.id}', n.name),
      for (final l in labels) ('label:$l', l),
      if (archived > 0) ('archive', 'Archiv ($archived)'),
    ];
    return Scaffold(
      appBar: AppBar(
          title: Text('a11chats', style: TextStyle(fontWeight: FontWeight.w700, color: t.colorScheme.primary))),
      body: Column(children: [
        Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                    hintText: 'Chats suchen',
                    isDense: true,
                    filled: true,
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Suche leeren', icon: const Icon(Icons.close), onPressed: () => setState(_search.clear)),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)))),
        SizedBox(
            height: 48,
            child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: chips.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) => ChoiceChip(
                    showCheckmark: false,
                    label: Text(chips[i].$2),
                    selected: _filter == chips[i].$1,
                    onSelected: (_) => setState(() => _filter = chips[i].$1)))),
        if (widget.account.cryptoProblem != null)
          Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(widget.account.cryptoProblem!, style: TextStyle(color: t.colorScheme.error))),
        Expanded(
            child: shown.isEmpty
                ? _empty(active.isEmpty)
                : ListView.builder(itemCount: shown.length, itemBuilder: (_, i) => _tile(shown[i], wide))),
      ]),
    );
  }

  Widget _empty(bool none) => Center(
      child: Padding(
          padding: const EdgeInsets.all(32),
          child: none && _client.prevBatch == null
              ? const CircularProgressIndicator()
              : Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(none ? 'Noch keine Chats. Verbinde zuerst ein Netzwerk.' : 'Keine passenden Chats.',
                      textAlign: TextAlign.center),
                  if (none) ...[
                    const SizedBox(height: 16),
                    FilledButton(onPressed: widget.onOpenNetworks, child: const Text('Netzwerk verbinden')),
                  ],
                ])));

  Widget _tile(Room r, bool wide) {
    final t = Theme.of(context);
    final s = t.colorScheme;
    final last = r.lastEvent;
    final unread = r.isUnread;
    final typing = r.typingUsers.isNotEmpty;
    final own = last != null && last.senderId == _client.userID;
    final text = typing
        ? 'schreibt …'
        : last == null
            ? ''
            : '${own ? 'Du: ' : r.isGroup ? '${last.senderFromMemoryOrFallback.calcDisplayname()}: ' : ''}${preview(last)}';
    return Dismissible(
      key: ValueKey('${r.id}${r.archived}'),
      background: _swipe(Alignment.centerLeft, Icons.mark_chat_read_outlined, s.secondaryContainer),
      secondaryBackground: _swipe(Alignment.centerRight, Icons.archive_outlined, s.tertiaryContainer),
      confirmDismiss: (d) async {
        await _do(() => d == DismissDirection.startToEnd ? _toggleRead(r) : r.setLowPriority(!r.archived));
        return false;
      },
      child: ListTile(
        selected: wide && _selected == r.id,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: A11Avatar(client: _client, name: r.title, uri: r.avatar, network: r.network),
        title: Text(r.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontWeight: unread ? FontWeight.w700 : FontWeight.w500)),
        subtitle: Text(text,
            maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: typing ? s.primary : s.onSurfaceVariant)),
        trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(last == null ? '' : listTime(last.originServerTs),
              style: t.textTheme.bodySmall?.copyWith(color: unread ? s.primary : s.onSurfaceVariant)),
          const SizedBox(height: 4),
          Row(mainAxisSize: MainAxisSize.min, spacing: 4, children: [
            if (r.muted) Icon(Icons.notifications_off_outlined, size: 16, color: s.onSurfaceVariant, semanticLabel: 'stumm'),
            if (r.isFavourite) Icon(Icons.push_pin, size: 16, color: s.onSurfaceVariant, semanticLabel: 'angepinnt'),
            if (unread)
              Badge(
                  backgroundColor: s.primary,
                  textColor: s.onPrimary,
                  label: r.notificationCount > 0 ? Text('${r.notificationCount}') : null),
          ]),
        ]),
        onTap: () => _open(r, wide),
        onLongPress: () => _menu(r),
      ),
    );
  }

  Widget _swipe(Alignment a, IconData i, Color c) =>
      Container(color: c, alignment: a, padding: const EdgeInsets.symmetric(horizontal: 24), child: Icon(i));
}
