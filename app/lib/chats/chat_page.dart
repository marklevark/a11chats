import 'dart:async';

import 'package:flutter/services.dart';
import 'package:matrix/matrix.dart' hide Contact, Device;
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../core/account.dart';
import '../core/ai.dart';
import '../core/background.dart';
import '../core/contacts.dart';
import '../core/device.dart';
import '../core/format.dart';
import '../core/networks.dart';
import '../theme.dart';
import 'avatar.dart';
import 'bubble.dart';
import 'composer.dart';
import 'dialogs.dart';
import 'stickers.dart';

/// Nachrichten, die im Verlauf eine eigene Zeile bekommen.
bool isVisible(Event e) {
  final rel = e.relationshipType;
  if (rel == RelationshipTypes.edit || rel == RelationshipTypes.reaction) return false;
  return e.type == EventTypes.Message ||
      e.type == EventTypes.Encrypted ||
      e.type == EventTypes.Sticker ||
      e.type.contains('poll.start');
}

/// Führt mehrere Verläufe zeitlich zusammen, neueste zuerst. Ein Verlauf, der
/// weiter zurückreicht als ein anderer noch unvollständiger, wird dort
/// abgeschnitten, damit später nichts dazwischenrutscht.
List<T> mergeTimelines<T>(List<({List<T> events, bool complete})> parts, DateTime Function(T) time) {
  if (parts.length == 1) return parts.single.events;
  DateTime? horizon;
  for (final p in parts) {
    if (p.complete || p.events.isEmpty) continue;
    final oldest = time(p.events.last);
    if (horizon == null || oldest.isAfter(horizon)) horizon = oldest;
  }
  return [
    for (final p in parts)
      for (final e in p.events)
        if (horizon == null || !time(e).isBefore(horizon)) e,
  ]..sort((a, b) => time(b).compareTo(time(a)));
}

class ChatPage extends StatefulWidget {
  const ChatPage(
      {super.key, required this.rooms, required this.account, required this.theme, this.embedded = false, this.focus});

  /// Meist ein Chat, bei zusammengefassten Personen mehrere. Der erste ist der aktuellste.
  final List<Room> rooms;
  final AccountService account;
  final ThemeSettings theme;
  final bool embedded;

  /// Fundstelle aus der Suche, die angezeigt werden soll.
  final Event? focus;
  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _input = TextEditingController();
  final _focusNode = FocusNode();
  final _scroll = ScrollController();
  final _target = GlobalKey();
  final _timelines = <String, Timeline>{};
  final _lastRead = <String, String>{};
  late Room _room = widget.focus?.room ?? widget.rooms.first;
  late Event? _found = widget.focus;
  Event? _reply;
  Event? _edit;
  bool _loadingMore = false;
  bool _atEnd = true;
  bool _thinking = false;
  Contact? _contact;
  Map<String, String> _transcripts = const {};
  late final StreamSubscription<SyncUpdate> _sync;

  @override
  void initState() {
    super.initState();
    Background.visible.addAll([for (final r in widget.rooms) r.id]);
    _load();
    _loadTranscripts();
    if (widget.rooms.first.isDirectChat) {
      widget.account.contacts.forRoom(_room).then((c) => mounted ? setState(() => _contact = c) : null).ignore();
    }
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 600) _more();
      final end = _scroll.position.pixels < 300;
      if (end != _atEnd) setState(() => _atEnd = end);
    });
    _sync = widget.account.client.onSync.stream.listen((s) {
      if (!mounted) return;
      setState(() {});
      if (s.rooms?.join?.values.any((r) => r.accountData?.isNotEmpty ?? false) ?? false) _loadTranscripts();
    });
  }

  @override
  void dispose() {
    Background.visible.removeAll([for (final r in widget.rooms) r.id]);
    _sync.cancel();
    for (final t in _timelines.values) {
      t.cancelSubscriptions();
    }
    _input.dispose();
    _focusNode.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadTranscripts() async {
    final all = <String, String>{};
    for (final r in widget.rooms) {
      all.addAll(await widget.account.store.transcripts(r));
    }
    if (mounted) setState(() => _transcripts = all);
  }

  Future<void> _load() async {
    final found = _found;
    for (final r in found == null ? widget.rooms : [found.room]) {
      final t = await r.getTimeline(
          eventContextId: found == null ? null : EventId(found.eventId),
          onUpdate: () {
            if (!mounted) return;
            setState(() {});
            _markRead();
          });
      if (!mounted) return t.cancelSubscriptions();
      setState(() => _timelines[r.id] = t);
      t.requestKeys(onlineKeyBackupOnly: false);
    }
    if (found != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final c = _target.currentContext;
        if (c != null) Scrollable.ensureVisible(c, alignment: 0.5);
      });
      return;
    }
    _markRead();
    if (_events.length < 20) await _more();
  }

  /// Von einer Fundstelle zurück zu den neuesten Nachrichten.
  Future<void> _toEnd() async {
    if (_found != null) {
      for (final t in _timelines.values) {
        t.cancelSubscriptions();
      }
      setState(() {
        _timelines.clear();
        _found = null;
      });
      await _load();
    }
    if (_scroll.hasClients) {
      await _scroll.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    }
  }

  List<Event> get _events => mergeTimelines([
        for (final t in _timelines.values)
          (events: t.events.where(isVisible).toList(), complete: !t.canRequestHistory),
      ], (e) => e.originServerTs);

  Future<void> _more() async {
    if (_loadingMore) return;
    final open = _timelines.values.where((t) => t.canRequestHistory && t.events.isNotEmpty).toList()
      ..sort((a, b) => b.events.last.originServerTs.compareTo(a.events.last.originServerTs));
    if (open.isEmpty) return;
    setState(() => _loadingMore = true);
    try {
      await open.first.requestHistory(historyCount: 50);
    } catch (_) {
      // Beim nächsten Scrollen erneut versuchen.
    }
    if (mounted) setState(() => _loadingMore = false);
  }

  void _markRead() {
    if (_found != null) return;
    if (WidgetsBinding.instance.lifecycleState case final s? when s != AppLifecycleState.resumed) return;
    for (final MapEntry(key: id, value: t) in _timelines.entries) {
      final last = t.events.where((e) => e.status.isSynced).firstOrNull;
      if (last == null || last.eventId == _lastRead[id]) continue;
      _lastRead[id] = last.eventId;
      t.room.setReadMarker(EventId(last.eventId), mRead: last.eventId).ignore();
      if (t.room.markedUnread) t.room.markUnread(false).ignore();
    }
  }

  void _say(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _try(Future<void> Function() action) async {
    try {
      await action();
    } on ApiException catch (e) {
      _say(e.message);
    } catch (e, s) {
      Logs().e('Aktion fehlgeschlagen', e, s);
      _say('Das hat nicht geklappt. Bitte erneut versuchen.');
    }
  }

  Future<void> _actions(Event e) async {
    final tl = _timelines[e.room.id]!;
    final own = e.senderId == e.room.client.userID;
    final display = e.getDisplayEvent(tl);
    final text = display.messageType == MessageTypes.Text;
    final store = widget.account.store;
    await showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (c) {
          Widget item(IconData i, String t, Future<void> Function() f) => ListTile(
              leading: Icon(i),
              title: Text(t),
              onTap: () {
                Navigator.pop(c);
                _try(f);
              });
          return SafeArea(
              child: SingleChildScrollView(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (e.room.can('reaction'))
              Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                for (final emoji in const ['👍', '❤️', '😂', '😮', '😢', '🙏'])
                  IconButton(
                      tooltip: 'Mit $emoji reagieren',
                      onPressed: () {
                        Navigator.pop(c);
                        _react(e, emoji);
                      },
                      icon: Text(emoji, style: const TextStyle(fontSize: 26))),
              ]),
            if (e.status.isError) item(Icons.refresh, 'Erneut senden', () async => e.sendAgain()),
            if (e.room.can('reply')) item(Icons.reply, 'Antworten', () async => _startReply(e)),
            if (text)
              item(Icons.copy_outlined, 'Kopieren',
                  () => Clipboard.setData(ClipboardData(text: display.plaintextBody))),
            if (display.messageType == MessageTypes.Audio && !_transcripts.containsKey(e.eventId))
              item(Icons.notes, 'In Text umwandeln', () => _transcribe(e)),
            if (e.messageType == MessageTypes.Sticker || isGif(e))
              item(Icons.bookmark_add_outlined, 'Zur Sammlung hinzufügen', () async {
                await rememberSticker(widget.account, e);
                _say('Gemerkt. Du findest es beim Schreiben unter Sticker.');
              }),
            if (own && text && e.room.can('edit'))
              item(Icons.edit_outlined, 'Bearbeiten', () async {
                setState(() => (_edit = e, _reply = null, _room = e.room));
                _input.text = display.plaintextBody;
                _focusNode.requestFocus();
              }),
            if (own && e.canRedact)
              e.room.can('delete')
                  ? item(Icons.delete_outline, 'Für alle löschen', () async => e.redactEvent())
                  : item(Icons.delete_outline, 'Nur hier löschen', () async => e.redactEvent()),
            if (store.groqKey.isEmpty && display.messageType == MessageTypes.Audio)
              const Padding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Text('Für die Umwandlung in Text fehlt noch der Groq-Schlüssel in den Einstellungen.')),
          ])));
        });
  }

  void _startReply(Event e) {
    setState(() => (_reply = e, _edit = null, _room = e.room));
    _focusNode.requestFocus();
  }

  Future<void> _react(Event e, String emoji) => _try(() async {
        final mine = e
            .aggregatedEvents(_timelines[e.room.id]!, RelationshipTypes.reaction)
            .where((r) => r.senderId == e.room.client.userID && reactionKey(r) == emoji)
            .firstOrNull;
        mine != null ? await mine.redactEvent() : await e.room.sendReaction(EventId(e.eventId), emoji);
      });

  String _needKey() {
    final key = widget.account.store.groqKey;
    if (key.isEmpty) throw ApiException('Trage zuerst in den Einstellungen deinen Groq-Schlüssel ein.');
    return key;
  }

  Future<void> _transcribe(Event e) async {
    _needKey();
    setState(() => _transcripts = {..._transcripts, e.eventId: 'Wird umgewandelt …'});
    try {
      final text = await transcribe(widget.account, e);
      if (mounted) setState(() => _transcripts = {..._transcripts, e.eventId: text});
    } catch (_) {
      if (mounted) setState(() => _transcripts = {..._transcripts}..remove(e.eventId));
      rethrow;
    }
  }

  /// Die letzten Nachrichten als Text für die KI, ohne Medien.
  String _material(int count) {
    final own = widget.account.client.userID;
    return [
      for (final e in _events.take(count).toList().reversed)
        if (!e.redacted && e.type == EventTypes.Message)
          '${e.senderId == own ? 'Ich' : e.senderFromMemoryOrFallback.calcDisplayname()}: '
              '${_transcripts[e.eventId] ?? preview(e.getDisplayEvent(_timelines[e.room.id]!))}',
    ].join('\n');
  }

  Future<void> _ask(Future<void> Function(Ai ai) action) => _try(() async {
        final ai = Ai(_needKey());
        setState(() => _thinking = true);
        try {
          await action(ai);
        } finally {
          if (mounted) setState(() => _thinking = false);
        }
      });

  Future<void> _call({required bool video}) => _try(() async {
        final c = _contact;
        final ok = await Device.instance
            .call(_room.network?.id ?? '', phone: c?.phone, username: c?.username, video: video);
        if (!ok) throw ApiException('Für diesen Kontakt ist keine Nummer bekannt.');
      });

  Future<void> _background() async {
    final store = widget.account.store;
    final current = store.backgrounds[widget.rooms.first.id];
    final pick = await showDialog<String>(
        context: context,
        builder: (c) => SimpleDialog(title: const Text('Hintergrund dieses Chats'), children: [
              for (final name in ['', ...backgrounds.keys])
                ListTile(
                    leading: CircleAvatar(
                        backgroundColor: widget.theme
                            .chatBackground(Theme.of(c).colorScheme, name.isEmpty ? widget.theme.background : name)),
                    title: Text(name.isEmpty ? 'Wie in den Einstellungen' : name),
                    trailing: name == (current ?? '') ? const Icon(Icons.check) : null,
                    onTap: () => Navigator.pop(c, name)),
            ]));
    if (pick == null) return;
    await _try(() => store.setBackground(widget.rooms.first.id, pick.isEmpty ? null : pick));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final s = t.colorScheme;
    final store = widget.account.store;
    final typing = widget.rooms.any((r) => r.othersTyping);
    final names = {for (final r in widget.rooms) ?r.network?.name}.join(', ');
    final members = _room.isGroup ? '${_room.summary.mJoinedMemberCount ?? 0} Mitglieder' : '';
    final sub = typing ? 'schreibt …' : [names, members].where((x) => x.isNotEmpty).join(', ');
    final canCall = _room.isDirectChat && _room.network != null;
    final mobile = _room.network?.id == 'whatsapp' || _room.network?.id == 'signal';
    final auto = store.autoTranscribe.contains(_room.id);
    return Scaffold(
      appBar: AppBar(
          automaticallyImplyLeading: !widget.embedded,
          titleSpacing: widget.embedded ? 16 : 0,
          bottom: _thinking
              ? const PreferredSize(preferredSize: Size.fromHeight(3), child: LinearProgressIndicator(minHeight: 3))
              : null,
          title: Row(children: [
            A11Avatar(client: _room.client, name: _room.title, uri: _room.avatar, size: 40),
            const SizedBox(width: 12),
            Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(widget.rooms.first.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
              if (sub.isNotEmpty)
                Text(sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.textTheme.bodySmall?.copyWith(color: typing ? s.primary : s.onSurfaceVariant)),
            ])),
          ]),
          actions: [
            if (canCall && mobile)
              IconButton(
                  tooltip: 'Videoanruf', onPressed: () => _call(video: true), icon: const Icon(Icons.videocam_outlined)),
            if (canCall)
              IconButton(
                  tooltip: mobile || _room.network?.id == 'gmessages' ? 'Anrufen' : 'In der Original-App öffnen',
                  onPressed: () => _call(video: false),
                  icon: Icon(mobile || _room.network?.id == 'gmessages' ? Icons.call_outlined : Icons.open_in_new)),
            PopupMenuButton<Future<void> Function()>(
                tooltip: 'Mehr',
                onSelected: (f) => f(),
                itemBuilder: (_) => [
                      PopupMenuItem(
                          value: () => _ask((ai) async {
                                final text = await ai.summarize(_material(150));
                                if (context.mounted) await showText(context, 'Zusammenfassung', text);
                              }),
                          child: const Text('Zusammenfassen')),
                      PopupMenuItem(
                          value: () => _ask((ai) async {
                                final text = await ai.reply(_material(30));
                                if (mounted) _input.text = text.trim();
                              }),
                          child: const Text('Antwort vorschlagen')),
                      CheckedPopupMenuItem(
                          checked: auto,
                          value: () => _try(() async {
                                _needKey();
                                await store.setAutoTranscribe(_room.id, !auto);
                              }),
                          child: const Text('Sprachnachrichten immer umwandeln')),
                      PopupMenuItem(value: _background, child: const Text('Hintergrund ändern')),
                    ]),
          ]),
      body: ChatBackdrop(
        color: widget.theme.chatBackground(s, store.backgrounds[widget.rooms.first.id]),
        pattern: widget.theme.pattern,
        child: Column(children: [
          Expanded(
              child: Stack(children: [
            Positioned.fill(child: _messages()),
            if (!_atEnd || _found != null)
              Positioned(
                  right: 12,
                  bottom: 12,
                  child: FloatingActionButton.small(
                      heroTag: null,
                      tooltip: 'Zu den neuesten Nachrichten',
                      backgroundColor: s.surface,
                      foregroundColor: s.onSurface,
                      onPressed: _toEnd,
                      child: const Icon(Icons.keyboard_arrow_down))),
          ])),
          Composer(
              key: ValueKey(_room.id),
              account: widget.account,
              room: _room,
              input: _input,
              focus: _focusNode,
              reply: _reply,
              edit: _edit,
              others: widget.rooms,
              onRoom: (r) => setState(() => (_room = r, _reply = null, _edit = null)),
              onDone: () {
                if (mounted) setState(() => _reply = _edit = null);
              }),
        ]),
      ),
    );
  }

  Widget _messages() {
    if (_timelines.isEmpty) return const Center(child: CircularProgressIndicator());
    final events = _events;
    if (events.isEmpty && !_loadingMore) return const Center(child: Text('Noch keine Nachrichten.'));
    final many = widget.rooms.length > 1;
    return ListView.builder(
      controller: _scroll,
      reverse: true,
      padding: const EdgeInsets.symmetric(vertical: 8),
      // Rund um eine Fundstelle wird alles aufgebaut, damit sie anspringbar ist.
      scrollCacheExtent: _found == null ? null : const ScrollCacheExtent.pixels(20000),
      itemCount: events.length + (_loadingMore ? 1 : 0),
      itemBuilder: (context, i) {
        if (i == events.length) {
          return const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()));
        }
        final e = events[i];
        final older = i + 1 < events.length ? events[i + 1] : null;
        final newDay = older == null || dayOf(older.originServerTs) != dayOf(e.originServerTs);
        final found = e.eventId == _found?.eventId;
        return Column(key: found ? _target : ValueKey(e.transactionId ?? e.eventId), children: [
          if (newDay) _DayMark(dayLabel(e.originServerTs)),
          ColoredBox(
              color: found ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.18) : Colors.transparent,
              child: MessageBubble(
                  event: e,
                  timeline: _timelines[e.room.id]!,
                  theme: widget.theme,
                  first: newDay || older.senderId != e.senderId,
                  showName: e.room.isGroup,
                  network: many && (newDay || older.room.id != e.room.id) ? e.room.network?.name : null,
                  transcript: _transcripts[e.eventId],
                  onReply: e.room.can('reply') ? () => _startReply(e) : null,
                  onActions: () => _actions(e),
                  onReact: (k) => _react(e, k))),
        ]);
      },
    );
  }
}

class _DayMark extends StatelessWidget {
  const _DayMark(this.text);
  final String text;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: DecoratedBox(
            decoration: BoxDecoration(color: t.colorScheme.surface, borderRadius: BorderRadius.circular(8)),
            child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                child: Text(text, style: t.textTheme.labelMedium?.copyWith(color: t.colorScheme.onSurfaceVariant)))));
  }
}
