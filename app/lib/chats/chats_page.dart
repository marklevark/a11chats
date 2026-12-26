import 'dart:async';

import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:matrix/matrix.dart' hide Contact, Device;
import 'package:material_ui/material_ui.dart';

import '../core/account.dart';
import '../core/device.dart';
import '../core/format.dart';
import '../core/networks.dart';
import '../theme.dart';
import 'avatar.dart';
import 'chat_page.dart';
import 'new_chat_page.dart';
import 'search_view.dart';
import '../core/i18n.dart';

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

/// Fasst Chats derselben Person zu einer Zeile zusammen, der aktuellste steht vorn.
List<List<Room>> groupPeople(List<Room> shown, Iterable<Room> all, List<String> Function(String id) personOf) {
  final byId = {for (final r in all) r.id.toString(): r};
  final seen = <String>{};
  final out = <List<Room>>[];
  for (final r in shown) {
    if (seen.contains(r.id)) continue;
    final group = [
      for (final id in personOf(r.id))
        if (byId[id] case final x? when x.membership == Membership.join) x,
    ]..sort((a, b) => b.latestEventReceivedTime.compareTo(a.latestEventReceivedTime));
    if (group.isEmpty) group.add(r);
    seen.addAll([for (final g in group) g.id]);
    out.add(group);
  }
  return out;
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
  Event? _focus;
  bool _wide = false, _filters = true;
  late final StreamSubscription<String> _opened;

  Client get _client => widget.account.client;

  @override
  void initState() {
    super.initState();
    _sync = _client.onSync.stream.listen((_) => mounted ? setState(() {}) : null);
    widget.account.store.addListener(_changed);
    _opened = Device.instance.opened.listen(_openId);
    Device.instance.initialRoom().then((id) => id == null ? null : _openId(id)).ignore();
  }

  void _changed() => mounted ? setState(() {}) : null;

  void _openId(String id) {
    final room = _client.getRoomById(RoomId(id));
    if (room == null || !mounted) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
    _open(_person(room));
  }

  List<Room> _person(Room r) => groupPeople([r], _client.rooms, widget.account.store.personOf).first;

  @override
  void dispose() {
    widget.account.store.removeListener(_changed);
    _opened.cancel();
    _sync.cancel();
    _search.dispose();
    super.dispose();
  }

  void _open(List<Room> rooms, {Event? focus}) {
    FocusScope.of(context).unfocus();
    if (_wide) {
      setState(() => (_selected = rooms.first.id, _focus = focus));
    } else {
      Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => ChatPage(rooms: rooms, account: widget.account, theme: widget.theme, focus: focus)));
    }
  }

  Future<void> _newChat() async {
    final id = await Navigator.of(context)
        .push<String>(MaterialPageRoute(builder: (_) => NewChatPage(account: widget.account)));
    if (id == null || !mounted) return;
    // Der Chat erscheint mit der nächsten Synchronisierung.
    for (var i = 0; i < 40 && _client.getRoomById(RoomId(id)) == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    _openId(id);
  }

  Future<void> _merge(Room r) async {
    final same = await widget.account.contacts.samePerson(r);
    if (!mounted) return;
    final other = await showDialog<Room>(
        context: context, builder: (_) => _PickRoom(client: _client, self: r, suggested: same));
    if (other != null) await widget.account.store.mergePeople(r.id, other.id);
  }

  Future<void> _do(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(tr('That didn\'t work. Please try again.'))));
      }
    }
    if (mounted) setState(() {});
  }

  Future<void> _menu(Room r) => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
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
            item(Icons.push_pin_outlined, r.isFavourite ? tr('Unpin') : tr('Pin'),
                () => r.setFavourite(!r.isFavourite)),
            item(r.isUnread ? Icons.mark_chat_read_outlined : Icons.mark_chat_unread_outlined,
                r.isUnread ? tr('Mark as read') : tr('Mark as unread'), () => _toggleRead(r)),
            item(r.muted ? Icons.notifications_outlined : Icons.notifications_off_outlined,
                r.muted ? tr('Unmute') : tr('Mute'),
                () => r.setPushRuleState(r.muted ? PushRuleState.notify : PushRuleState.dontNotify)),
            item(r.archived ? Icons.unarchive_outlined : Icons.archive_outlined,
                r.archived ? tr('Unarchive') : tr('Archive'), () => r.setLowPriority(!r.archived)),
            item(Icons.sell_outlined, tr('Edit labels'), () => _editLabels(r)),
            if (r.isDirectChat) item(Icons.merge, tr('Merge with another chat'), () => _merge(r)),
            if (widget.account.store.personOf(r.id).length > 1)
              item(Icons.call_split, tr('Split merged chats'), () => widget.account.store.splitPerson(r.id)),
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
                  title: Text(tr('Labels')),
                  content: SingleChildScrollView(
                      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Wrap(spacing: 8, children: [
                      for (final l in {...known, ...chosen}.toList()..sort())
                        FilterChip(
                            label: Text(l),
                            selected: chosen.contains(l),
                            onSelected: (v) => update(() => v ? chosen.add(l) : chosen.remove(l))),
                    ]),
                    TextField(controller: input, decoration: InputDecoration(labelText: tr('New label'))),
                  ])),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
                    TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('Save'))),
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
        final wide = _wide = box.maxWidth >= 760;
        final list = _list(wide);
        if (!wide) return list;
        final room = _selected == null ? null : _client.getRoomById(RoomId(_selected!));
        return Row(children: [
          SizedBox(width: 380, child: list),
          const VerticalDivider(width: 1),
          Expanded(
              child: room == null
                  ? Center(child: Text(tr('Select a chat on the left.')))
                  : ChatPage(
                      key: ValueKey('${room.id}${_focus?.eventId}'),
                      rooms: _person(room),
                      account: widget.account,
                      theme: widget.theme,
                      focus: _focus,
                      embedded: true)),
        ]);
      });

  Widget _list(bool wide) {
    final t = Theme.of(context);
    final all = _client.rooms;
    final active = filterRooms(all, filter: 'all');
    final shown = groupPeople(
        filterRooms(all, filter: _filter, query: _search.text), all, widget.account.store.personOf);
    final searching = _search.text.trim().length > 1;
    final archived = filterRooms(all, filter: 'archive').length;
    final nets = {for (final r in active) ?r.network}.toList();
    final labels = {for (final r in active) ...r.labels}.toList()..sort();
    final chips = <(String, String)>[
      ('all', tr('All')),
      ('unread', tr('Unread')),
      ('groups', tr('Groups')),
      for (final n in nets) ('net:${n.id}', n.name),
      for (final l in labels) ('label:$l', l),
      if (archived > 0) ('archive', tr('Archive ({0})', [archived])),
    ];
    return Scaffold(
      floatingActionButton: FloatingActionButton(
          heroTag: null, tooltip: tr('New chat'), onPressed: _newChat, child: const Icon(Icons.add_comment_outlined)),
      // Der Startfokus liegt auf der Seite. Sonst bekäme ihn das Suchfeld, und im Browser
      // würde ein Tipp darauf mit Bedienhilfen nichts mehr bewirken.
      body: Focus(autofocus: true, child: SafeArea(bottom: false, child: Column(children: [
        Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                    hintText: tr('Search chats and messages'),
                    isDense: true,
                    filled: true,
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: tr('Clear search'), icon: const Icon(Icons.close), onPressed: () => setState(_search.clear)),
                    fillColor: t.colorScheme.surfaceContainerHigh,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(26), borderSide: BorderSide.none)))),
        // Beim Lesen nach unten stört die Filterzeile, beim Hochscrollen kommt sie zurück.
        ClipRect(
            child: AnimatedAlign(
                alignment: Alignment.bottomCenter,
                heightFactor: _filters || searching ? 1 : 0,
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                child: SizedBox(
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
                            onSelected: (_) => setState(() => _filter = chips[i].$1)))))),
        if (widget.account.cryptoProblem != null)
          Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(widget.account.cryptoProblem!, style: TextStyle(color: t.colorScheme.error))),
        Expanded(
            child: searching
                ? SearchView(
                    key: ValueKey(_search.text.trim()),
                    client: _client,
                    query: _search.text.trim(),
                    chats: [for (final p in shown) _tile(p, wide)],
                    rooms: [for (final r in all) if (r.membership == Membership.join && !r.isSpace && !r.isBridgeControl) r],
                    onOpen: (e) => _open(_person(e.room), focus: e))
                : shown.isEmpty
                ? _empty(active.isEmpty)
                : NotificationListener<UserScrollNotification>(
                    onNotification: _scrolled,
                    child: ListView.builder(
                        padding: const EdgeInsets.only(bottom: 88),
                        itemCount: shown.length,
                        itemBuilder: (_, i) => _tile(shown[i], wide)))),
      ]))),
    );
  }

  bool _scrolled(UserScrollNotification n) {
    final show = switch (n.direction) {
      ScrollDirection.reverse => false,
      ScrollDirection.forward => true,
      ScrollDirection.idle => _filters,
    };
    // Kurze Listen füllen den Bildschirm nicht, dort bleibt alles stehen.
    if (show != _filters && (show || n.metrics.maxScrollExtent > 120)) setState(() => _filters = show);
    return false;
  }

  Widget _empty(bool none) => Center(
      child: Padding(
          padding: const EdgeInsets.all(32),
          child: none && _client.prevBatch == null
              ? const CircularProgressIndicator()
              : Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(none ? tr('No chats yet. Connect a network first.') : tr('No matching chats.'),
                      textAlign: TextAlign.center),
                  if (none) ...[
                    const SizedBox(height: 16),
                    FilledButton(onPressed: widget.onOpenNetworks, child: Text(tr('Connect a network'))),
                  ],
                ])));

  Widget _tile(List<Room> person, bool wide) {
    final r = person.first;
    final t = Theme.of(context);
    final s = t.colorScheme;
    final last = r.lastEvent;
    final unread = person.any((x) => x.isUnread);
    final count = person.fold(0, (n, x) => n + x.notificationCount);
    final typing = person.any((x) => x.othersTyping);
    final own = last != null && last.senderId == _client.userID;
    final text = typing
        ? tr('typing …')
        : last == null
            ? ''
            : '${own ? tr('You: ') : r.isGroup ? '${last.senderFromMemoryOrFallback.calcDisplayname()}: ' : ''}${preview(last)}';
    return Dismissible(
      key: ValueKey('${r.id}${r.archived}'),
      background: _swipe(Alignment.centerLeft, Icons.mark_chat_read_outlined, s.secondaryContainer),
      secondaryBackground: _swipe(Alignment.centerRight, Icons.archive_outlined, s.tertiaryContainer),
      confirmDismiss: (d) async {
        await _do(() => d == DismissDirection.startToEnd ? _toggleRead(r) : r.setLowPriority(!r.archived));
        return false;
      },
      child: GestureDetector(
        onSecondaryTap: () => _menu(r),
        child: ListTile(
        selected: wide && person.any((x) => x.id == _selected),
        selectedTileColor: s.surfaceContainerHigh,
        selectedColor: s.onSurface,
        visualDensity: VisualDensity.standard,
        minTileHeight: widget.theme.dense ? 56 : 72,
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: widget.theme.dense ? 0 : 4),
        leading: A11Avatar(client: _client, name: r.title, uri: r.avatar, network: r.network, size: widget.theme.dense ? 42 : 52),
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
            if (r.muted) Icon(Icons.notifications_off_outlined, size: 16, color: s.onSurfaceVariant, semanticLabel: tr('muted')),
            if (r.isFavourite) Icon(Icons.push_pin, size: 16, color: s.onSurfaceVariant, semanticLabel: tr('pinned')),
            if (unread)
              Badge(
                  backgroundColor: s.primary,
                  textColor: s.onPrimary,
                  label: count > 0 ? Text('$count') : null),
          ]),
        ]),
        onTap: () => _open(person),
        onLongPress: () => _menu(r),
        ),
      ),
    );
  }

  Widget _swipe(Alignment a, IconData i, Color c) =>
      Container(color: c, alignment: a, padding: const EdgeInsets.symmetric(horizontal: 24), child: Icon(i));
}

/// Auswahl eines zweiten Chats derselben Person.
class _PickRoom extends StatefulWidget {
  const _PickRoom({required this.client, required this.self, required this.suggested});
  final Client client;
  final Room self;
  final List<Room> suggested;
  @override
  State<_PickRoom> createState() => _PickRoomState();
}

class _PickRoomState extends State<_PickRoom> {
  String _query = '';
  @override
  Widget build(BuildContext context) {
    final rooms = [
      ...widget.suggested,
      for (final r in filterRooms(widget.client.rooms, filter: 'all', query: _query))
        if (r.isDirectChat && !widget.suggested.contains(r)) r,
    ].where((r) => r.id != widget.self.id && r.title.toLowerCase().contains(_query.toLowerCase())).toList();
    return AlertDialog(
      title: Text(tr('Merge with {0}', [widget.self.title])),
      content: SizedBox(
          width: 400,
          height: 420,
          child: Column(children: [
            TextField(
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(isDense: true, prefixIcon: Icon(Icons.search), hintText: tr('Search chat'))),
            const SizedBox(height: 8),
            Expanded(
                child: ListView(children: [
              for (final r in rooms)
                ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: A11Avatar(client: widget.client, name: r.title, uri: r.avatar, network: r.network, size: 40),
                    title: Text(r.title),
                    subtitle: Text(widget.suggested.contains(r) ? tr('Same phone number') : r.network?.name ?? ''),
                    onTap: () => Navigator.pop(context, r)),
            ])),
          ])),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancel')))],
    );
  }
}
