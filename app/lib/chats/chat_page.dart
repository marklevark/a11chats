import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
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
import '../core/poll.dart';
import '../core/search.dart';
import '../theme.dart';
import 'avatar.dart';
import 'bubble.dart';
import 'chat_actions.dart';
import 'composer.dart';
import 'dialogs.dart';
import 'forward_page.dart';
import 'gallery.dart';
import 'image_editor.dart';
import 'info_page.dart';
import 'media.dart';
import 'search_view.dart';
import 'stickers.dart';
import '../core/i18n.dart';
import '../core/sticker.dart';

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

/// Lädt Verlauf nach, bis [want] weitere Nachrichten zu sehen sind oder nichts mehr kommt.
///
/// Eine einzelne Seite reicht nicht: Bearbeitungen, Reaktionen und nachgereichte
/// Medien haben keine eigene Zeile und können in großen Chats Hunderte Einträge
/// am Stück füllen. Nach einem Neustart kommt zudem erst schon Bekanntes noch einmal.
Future<void> loadOlder(Iterable<Timeline> Function() shown, int Function() visible,
    {int want = 20, bool Function()? stopped}) async {
  final target = visible() + want;
  final stuck = <Timeline>{};
  var count = 50;
  while (visible() < target && !(stopped?.call() ?? false)) {
    final open = shown().where((t) => t.canRequestHistory && !stuck.contains(t)).toList();
    if (open.isEmpty) return;
    // Zuerst der Verlauf, der am wenigsten weit zurückreicht. Ein leerer kommt vor allen anderen.
    final t = open.reduce((a, b) =>
        a.events.isEmpty || (b.events.isNotEmpty && !b.events.last.originServerTs.isAfter(a.events.last.originServerTs))
            ? a
            : b);
    final before = (t.events.length, t.room.prev_batch, visible());
    await t.requestHistory(historyCount: count);
    if (t.events.length == before.$1 && t.room.prev_batch == before.$2) stuck.add(t);
    count = visible() == before.$3 ? 200 : 50;
  }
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

  /// Der Chat mit der neuesten Nachricht, egal von wem.
  late Room _latest = widget.rooms.first;
  late Event? _found = widget.focus;
  Event? _reply;
  Event? _edit;
  bool _loadingMore = false;

  /// Älteres ließ sich nicht laden, etwa ohne Verbindung.
  bool _moreFailed = false;
  final _atEnd = ValueNotifier(true);

  /// Fertige Zeilen und woraus sie entstanden sind. Hat sich nichts davon
  /// geändert, überspringt Flutter die Zeile beim nächsten Aufbau.
  final _rows = <String, (List<Object?>, Widget)>{};

  /// Neueste Zeile beim letzten Aufbau und Zeilen, die gerade erst dazukamen.
  Event? _newest;
  final _fresh = <String>{};

  /// Der Übergang in den Chat ist fertig.
  bool _entered = false;
  Animation<double>? _entering;

  /// So viele Zeilen sind währenddessen schon aufgebaut. Alle in einem Bild
  /// würden den Übergang sichtbar anhalten.
  int _revealed = _step;
  static const _step = 4;

  /// Nur der Verlauf dieses Chats, wenn mehrere zusammengefasst sind.
  String? _only;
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
      if (_found != null && _scroll.position.pixels < 400) _newer();
      _atEnd.value = _scroll.position.pixels < 300;
    });
    widget.account.store.addListener(_changed);
    // Nur was diese Chats betrifft: sonst baut jede Nachricht, Lesebestätigung
    // oder Tippanzeige in irgendeinem anderen Chat den ganzen Verlauf neu auf.
    _sync = widget.account.client.onSync.stream.listen((s) {
      if (!mounted) return;
      final mine = [for (final r in widget.rooms) s.rooms?.join?[r.id]].nonNulls;
      if (mine.isEmpty) return;
      setState(() {});
      if (mine.any((r) => r.accountData?.isNotEmpty ?? false)) _loadTranscripts();
      // Nach einer Lücke beginnt der Verlauf mit wenigen Einträgen neu.
      if (_found == null && mine.any((r) => r.timeline?.limited ?? false)) _refill();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_entered || _entering != null) return;
    final route = ModalRoute.of(context), a = route?.animation;
    // Im ersten Bild misst Flutter die Seite unsichtbar aus und meldet den
    // Übergang so lange als fertig.
    if (a == null || a.isCompleted && !route!.offstage) {
      _entered = true;
    } else {
      _entering = a..addStatusListener(_onEntering);
    }
  }

  void _onEntering(AnimationStatus s) {
    if (s != AnimationStatus.completed) return;
    _entering?.removeStatusListener(_onEntering);
    _entering = null;
    if (mounted) setState(() => _entered = true);
  }

  @override
  void dispose() {
    _entering?.removeStatusListener(_onEntering);
    _atEnd.dispose();
    Background.visible.removeAll([for (final r in widget.rooms) r.id]);
    widget.account.store.removeListener(_changed);
    _sync.cancel();
    for (final t in _timelines.values) {
      t.cancelSubscriptions();
    }
    _input.dispose();
    _focusNode.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _changed() => mounted ? setState(() {}) : null;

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
            setState(_follow);
            _markRead();
          });
      if (!mounted) return t.cancelSubscriptions();
      setState(() => _timelines[r.id] = t);
      t.requestKeys(onlineKeyBackupOnly: false);
    }
    if (found != null) {
      // Der Server liefert rundherum nur wenige Nachrichten, das füllt keinen Bildschirm.
      final t = _timelines[found.room.id];
      try {
        if (t != null && t.canRequestFuture) await t.requestFuture(historyCount: 30);
        if (t != null && t.canRequestHistory) await t.requestHistory(historyCount: 30);
      } catch (_) {
        // Beim Scrollen wird erneut geladen.
      }
      if (!mounted) return;
      setState(() {});
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final c = _target.currentContext;
        if (c != null) Scrollable.ensureVisible(c, alignment: 0.5);
      });
      return;
    }
    setState(_follow);
    _markRead();
    if (_events.length < 20) await _more();
  }

  /// Hierüber wird geschrieben: bei einer Antwort im Chat der Nachricht, sonst
  /// im oben gewählten, sonst in dem mit der neuesten Nachricht, auch einer eigenen.
  Room get _room =>
      (_reply ?? _edit)?.room ?? widget.rooms.where((r) => r.id == _only).firstOrNull ?? _latest;

  void _follow() {
    // Rund um eine Fundstelle sind die neuesten Nachrichten nicht geladen.
    if (widget.rooms.length < 2 || _found != null) return;
    final last = _merge(_timelines.values).firstOrNull;
    if (last != null) _latest = last.room;
  }

  /// Zeigt nur den Verlauf eines Chats oder mit null wieder alle.
  Future<void> _filter(Room? r) async {
    setState(() {
      _only = r?.id;
      _newest = null;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (_found != null) {
      _drop();
      setState(() => _found = null);
      await _load();
    } else if (_events.length < 20) {
      await _more();
    }
  }

  Iterable<Timeline> get _shown => _timelines.values.where((t) => _only == null || t.room.id == _only);

  /// Von einer Fundstelle zurück zu den neuesten Nachrichten.
  Future<void> _toEnd() async {
    if (_found != null) {
      _drop();
      setState(() => _found = null);
      await _load();
    }
    if (_scroll.hasClients) {
      await _scroll.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    }
  }

  List<Event> get _events => _merge(_shown);

  List<Event> _merge(Iterable<Timeline> timelines) => mergeTimelines([
        for (final t in timelines) (events: t.events.where(isVisible).toList(), complete: !t.canRequestHistory),
      ], widget.account.outbox.order);

  Future<void> _more() async {
    if (_loadingMore || !_shown.any((t) => t.canRequestHistory)) return;
    setState(() {
      _loadingMore = true;
      _moreFailed = false;
    });
    var failed = false;
    try {
      await loadOlder(() => _shown, () => _events.length, stopped: () => !mounted);
    } catch (e) {
      Logs().w('Loading older messages failed', e);
      failed = true;
    }
    if (!mounted) return;
    setState(() {
      _loadingMore = false;
      _moreFailed = failed;
      _follow();
    });
  }

  Future<void> _refill() async {
    // Erst räumt der Verlauf selbst auf.
    await Future<void>.delayed(Duration.zero);
    if (mounted && _found == null && _events.length < 20) await _more();
  }

  bool _loadingNewer = false;

  /// Hinter einer Fundstelle weiterlesen. Neues kommt unten dazu, der sichtbare Teil bleibt stehen.
  Future<void> _newer() async {
    final t = _timelines.values.firstOrNull;
    if (_loadingNewer || t == null || !t.canRequestFuture) return;
    _loadingNewer = true;
    try {
      final before = _scroll.position.maxScrollExtent;
      await t.requestFuture(historyCount: 50);
      if (!mounted) return;
      setState(() {});
      await WidgetsBinding.instance.endOfFrame;
      if (_scroll.hasClients) {
        final grown = _scroll.position.maxScrollExtent - before;
        if (grown > 0) _scroll.jumpTo(_scroll.position.pixels + grown);
      }
    } catch (_) {
      // Beim nächsten Scrollen erneut versuchen.
    } finally {
      _loadingNewer = false;
    }
  }

  void _markRead() {
    if (_found != null) return;
    if (WidgetsBinding.instance.lifecycleState case final s? when s != AppLifecycleState.resumed) return;
    for (final MapEntry(key: id, value: t) in _timelines.entries) {
      // Was gerade ausgeblendet ist, hat niemand gelesen.
      if (_only != null && id != _only) continue;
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
      Logs().e('Action failed', e, s);
      _say(tr('That didn\'t work. Please try again.'));
    }
  }

  Future<void> _actions(Event e, {bool stack = false}) async {
    final tl = _timelines[e.room.id]!;
    final own = e.senderId == e.room.client.userID;
    final display = e.getDisplayEvent(tl);
    final poll = Poll.of(display);
    final text = poll == null && display.messageType == MessageTypes.Text;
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
                      tooltip: tr('React with {0}', [emoji]),
                      onPressed: () {
                        Navigator.pop(c);
                        _react(e, emoji);
                      },
                      icon: Text(emoji, style: const TextStyle(fontSize: 26))),
              ]),
            if (e.status.isError) item(Icons.refresh, tr('Send again'), () => widget.account.outbox.retry(e)),
            if (e.room.can('reply')) item(Icons.reply, tr('Reply'), () async => _startReply(e)),
            if (text || poll != null)
              item(Icons.copy_outlined, tr('Copy'),
                  () => Clipboard.setData(ClipboardData(text: poll?.text ?? display.plaintextBody))),
            if (display.messageType == MessageTypes.Audio && !_transcripts.containsKey(e.eventId))
              item(Icons.notes, tr('Convert to text'), () => _transcribe(e)),
            if (e.status.isSynced)
              item(store.isBookmarked(e.eventId) ? Icons.bookmark_remove_outlined : Icons.bookmark_add_outlined,
                  store.isBookmarked(e.eventId) ? tr('Remove bookmark') : tr('Bookmark'),
                  () => store.setBookmark(e.room.id, e.eventId, !store.isBookmarked(e.eventId))),
            if (e.messageType == MessageTypes.Sticker || isGif(e))
              item(Icons.add_reaction_outlined, tr('Add to collection'), () async {
                await rememberSticker(widget.account, e);
                _say(tr('Saved. You\'ll find it under Stickers when writing.'));
              }),
            if (own && text && e.room.can('edit'))
              item(Icons.edit_outlined, tr('Edit'), () async {
                setState(() => (_edit = e, _reply = null));
                _input.text = display.plaintextBody;
                _focusNode.requestFocus();
              }),
            // Bei einem Stapel wäre nicht klar, welches Bild gemeint ist. Einzeln geht es im Vollbild.
            if (own && e.canRedact && !stack)
              e.room.can('delete')
                  ? item(Icons.delete_outline, tr('Delete for everyone'), () async => e.redactEvent())
                  : item(Icons.delete_outline, tr('Delete only here'), () async => e.redactEvent()),
            if (store.groqKey.isEmpty && display.messageType == MessageTypes.Audio)
              Padding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Text(tr('To convert voice messages to text, add your Groq key in the settings.'))),
          ])));
        });
  }

  Event _display(Event e) => switch (_timelines[e.room.id]) { final t? => e.getDisplayEvent(t), null => e };

  List<Event> _visuals() => _events.where((e) => isVisual(_display(e))).toList();

  /// Öffnet ein Bild im Vollbild, von dort geht es zu allen anderen im Verlauf.
  Future<void> _open(Event e) async {
    final all = _visuals();
    final at = all.indexWhere((x) => x.eventId == e.eventId);
    if (at < 0) return;
    await Navigator.of(context).push(PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 180),
        reverseTransitionDuration: const Duration(milliseconds: 140),
        transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
        pageBuilder: (_, _, _) => MediaViewer(
            events: all, start: at, display: _display, actions: _mediaActions, older: _olderVisuals,
            onForward: _forward,
            canReply: (e) => e.room.canSendDefaultMessages && e.room.can('reply') && e.status.isSent,
            onReply: _replyTo,
            canReact: (e) => e.room.can('reaction') && e.status.isSent,
            reactions: _ownReactions,
            onReact: _react)));
  }

  /// Lädt den Verlauf weiter, bis wieder Bilder dabei sind.
  Future<List<Event>> _olderVisuals(Event oldest) async {
    while (mounted) {
      final all = _visuals();
      final at = all.indexWhere((x) => x.eventId == oldest.eventId);
      if (at >= 0 && at < all.length - 1) return all.sublist(at + 1);
      int loaded() => _shown.fold(0, (n, t) => n + t.events.length);
      final before = loaded();
      if (_loadingMore) {
        await Future<void>.delayed(const Duration(milliseconds: 200));
        continue;
      }
      if (!_shown.any((t) => t.canRequestHistory)) break;
      await _more();
      // Ohne Verbindung kommt nichts dazu, dann beim nächsten Wischen erneut.
      if (loaded() == before && _shown.any((t) => t.canRequestHistory)) throw TimeoutException('No older messages');
    }
    return const [];
  }

  Future<bool> _replyTo(Event e, String text) async {
    var ok = false;
    await _try(() async {
      await e.room.sendTextEvent(text, inReplyTo: e, parseCommands: false);
      ok = true;
      _say(tr('Reply sent.'));
    });
    return ok;
  }

  Set<String> _ownReactions(Event e) => switch (_timelines[e.room.id]) {
        final t? => {
            for (final r in e.aggregatedEvents(t, RelationshipTypes.reaction))
              if (!r.redacted && r.senderId == e.room.client.userID) ?reactionKey(r),
          },
        null => const {},
      };

  Future<void> _forward(Event e) async {
    final d = _display(e);
    final rooms = await Navigator.of(context).push<List<Room>>(
        MaterialPageRoute(builder: (_) => ForwardPage(client: widget.account.client, types: {d.messageType})));
    if (rooms == null) return;
    await _try(() async {
      for (final r in rooms) {
        final content = forwardContent(d, r);
        await (d.type == EventTypes.Sticker ? sendStickerContent(r, content) : r.sendEvent(content));
      }
      _say(tr('Forwarded.'));
    });
  }

  /// Das bearbeitete Bild geht als neues Foto in denselben Chat.
  Future<void> _editImage(Event e) => _try(() async {
        final bytes = (await loadAttachment(_display(e))).bytes;
        if (!mounted) return;
        final file = await Navigator.of(context)
            .push<MatrixImageFile>(MaterialPageRoute(builder: (_) => ImageEditor(bytes: bytes)));
        if (file == null) return;
        final ok = await widget.account.outbox.file(e.room, file).sent;
        _say(ok ? tr('Edited photo sent.') : tr('Not everything was sent. Long-press the failed message to send it again.'));
      });

  Future<void> _share(Event e) => _try(() async {
        final f = await loadAttachment(_display(e));
        await Device.instance.share(f.name, f.mimeType, f.bytes);
      });

  List<MediaAction> _mediaActions(Event e) {
    final store = widget.account.store;
    final marked = store.isBookmarked(e.eventId);
    final own = e.senderId == e.room.client.userID;
    final d = _display(e);
    return [
      if (d.messageType == MessageTypes.Image && !isGif(d) && e.room.canSendDefaultMessages && e.room.canSendType('m.image'))
        MediaAction(Icons.edit_outlined, tr('Edit'), () => _editImage(e)),
      if (Device.android) MediaAction(Icons.share_outlined, tr('Share'), () => _share(e)),
      if (e.status.isSynced)
        MediaAction(marked ? Icons.star : Icons.star_outline, marked ? tr('Remove bookmark') : tr('Bookmark'),
            () => _try(() => store.setBookmark(e.room.id, e.eventId, !marked))),
      MediaAction(Icons.chat_outlined, tr('Show in chat'), () => _try(() => _goTo(e)), closes: true),
      if (own && e.canRedact && e.status.isSent)
        MediaAction(Icons.delete_outline, e.room.can('delete') ? tr('Delete for everyone') : tr('Delete only here'),
            () => _try(() async => e.redactEvent()),
            closes: true, apart: true),
    ];
  }

  void _startReply(Event e) {
    setState(() => (_reply = e, _edit = null));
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
    if (key.isEmpty) throw ApiException(tr('First add your Groq key in the settings.'));
    return key;
  }

  Future<void> _transcribe(Event e) async {
    _needKey();
    setState(() => _transcripts = {..._transcripts, e.eventId: tr('Converting …')});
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
          '${e.senderId == own ? 'Me' : e.senderFromMemoryOrFallback.calcDisplayname()}: '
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

  /// Vom Namen in einer Gruppe zum Direktchat mit der Person.
  Future<void> _private(Event e) => _try(() async {
        if (_thinking) return;
        setState(() => _thinking = true);
        try {
          await writePrivately(widget.account, e.room, e.senderId);
        } finally {
          if (mounted) setState(() => _thinking = false);
        }
      });

  Future<void> _call({required bool video}) => _try(() async {
        final c = _contact;
        final ok = await Device.instance
            .call(_room.network?.id ?? '', phone: c?.phone, username: c?.username, video: video);
        if (!ok) throw ApiException(tr('No phone number is known for this contact.'));
      });

  /// Zeigt den Verlauf rund um eine Nachricht.
  Future<void> _goTo(Event e) async {
    _drop();
    setState(() {
      _found = e;
      _reply = _edit = null;
      // Sonst bliebe eine Fundstelle aus einem ausgeblendeten Chat unsichtbar.
      if (_only != e.room.id) _only = null;
    });
    await _load();
  }

  void _drop() {
    for (final t in _timelines.values) {
      t.cancelSubscriptions();
    }
    _timelines.clear();
    _rows.clear();
    _fresh.clear();
    _newest = null;
  }

  Future<void> _info() async {
    final e = await Navigator.of(context).push<Event>(MaterialPageRoute(
        builder: (_) => InfoPage(
            rooms: widget.rooms,
            account: widget.account,
            theme: widget.theme,
            contact: _contact,
            onCall: _call)));
    if (e != null && mounted) await _try(() => _goTo(e));
  }

  Future<void> _search() async {
    final e = await Navigator.of(context)
        .push<Event>(MaterialPageRoute(builder: (_) => SearchPage(rooms: widget.rooms)));
    if (e != null && mounted) await _try(() => _goTo(e));
  }

  Future<void> _toDate() async {
    final now = DateTime.now();
    final day = await showDatePicker(
        context: context, firstDate: DateTime(2005), lastDate: now, initialDate: _found?.originServerTs ?? now);
    if (day == null) return;
    await _try(() async {
      Event? first;
      for (final r in widget.rooms) {
        // Die Stelle kann auch eine unsichtbare Änderung sein, dann ist sie nur der Anker.
        final id = await eventAt(r, dayOf(day), Direction.f) ?? await eventAt(r, dayOf(day), Direction.b);
        final e = id == null ? null : await r.getEventById(EventId(id));
        if (e == null) continue;
        final near = (e.originServerTs.difference(day)).abs();
        if (first == null || near < first.originServerTs.difference(day).abs()) first = e;
      }
      if (first == null) throw ApiException(tr('No messages were found around this day.'));
      if (mounted) await _goTo(first);
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final s = t.colorScheme;
    final store = widget.account.store;
    final typing = widget.rooms.any((r) => r.othersTyping);
    final names = {for (final r in widget.rooms) ?r.network?.name}.join(', ');
    final members = _room.isGroup ? tr('{0} members', [_room.summary.mJoinedMemberCount ?? 0]) : '';
    final sub = typing ? tr('typing …') : [names, members].where((x) => x.isNotEmpty).join(', ');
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
          title: InkWell(onTap: _info, child: Row(children: [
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
          ])),
          actions: [
            if (canCall && mobile)
              IconButton(
                  tooltip: tr('Video call'), onPressed: () => _call(video: true), icon: const Icon(Icons.videocam_outlined)),
            if (canCall)
              IconButton(
                  tooltip: mobile || _room.network?.id == 'gmessages' ? tr('Call') : tr('Open in the original app'),
                  onPressed: () => _call(video: false),
                  icon: Icon(mobile || _room.network?.id == 'gmessages' ? Icons.call_outlined : Icons.open_in_new)),
            PopupMenuButton<Future<void> Function()>(
                tooltip: tr('More'),
                onSelected: (f) => f(),
                itemBuilder: (_) => [
                      PopupMenuItem(
                          value: _info, child: Text(_room.isGroup ? tr('Group info') : tr('Contact info'))),
                      PopupMenuItem(value: _search, child: Text(tr('Search'))),
                      PopupMenuItem(value: _toDate, child: Text(tr('Go to date'))),
                      PopupMenuItem(
                          value: () => _ask((ai) async {
                                final text = await ai.summarize(_material(150));
                                if (context.mounted) await showText(context, tr('Summary'), text);
                              }),
                          child: Text(tr('Summarize'))),
                      PopupMenuItem(
                          value: () => _ask((ai) async {
                                final text = await ai.reply(_material(30));
                                if (mounted) _input.text = text.trim();
                              }),
                          child: Text(tr('Suggest a reply'))),
                      CheckedPopupMenuItem(
                          checked: auto,
                          value: () => _try(() async {
                                _needKey();
                                await store.setAutoTranscribe(_room.id, !auto);
                              }),
                          child: Text(tr('Always convert voice messages'))),
                      PopupMenuItem(
                          value: () => _try(() => pickBackground(context, widget.account, widget.theme, widget.rooms.first)),
                          child: Text(tr('Change background'))),
                    ]),
          ]),
      body: ChatBackdrop(
        color: widget.theme.chatBackground(s, store.backgrounds[widget.rooms.first.id]),
        pattern: widget.theme.pattern,
        child: Column(children: [
          if (widget.rooms.length > 1) _filters(s),
          Expanded(
              child: Stack(children: [
            Positioned.fill(child: _messages()),
            Positioned(
                right: 12,
                bottom: 12,
                child: ValueListenableBuilder(
                    valueListenable: _atEnd,
                    builder: (_, end, _) => AnimatedSwitcher(
                        duration: const Duration(milliseconds: 160),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
                        child: end && _found == null
                            ? const SizedBox.shrink()
                            : FloatingActionButton.small(
                                heroTag: null,
                                tooltip: tr('To the latest messages'),
                                backgroundColor: s.surface,
                                foregroundColor: s.onSurface,
                                onPressed: _toEnd,
                                child: const Icon(Icons.keyboard_arrow_down))))),
          ])),
          Composer(
              account: widget.account,
              room: _room,
              input: _input,
              focus: _focusNode,
              reply: _reply,
              edit: _edit,
              merged: widget.rooms.length > 1,
              onDone: () {
                if (mounted) setState(() => _reply = _edit = null);
              }),
        ]),
      ),
    );
  }

  /// Schmale Leiste über dem Verlauf, um nur ein Netzwerk zu zeigen und darüber zu schreiben.
  Widget _filters(ColorScheme s) {
    Widget chip(String label, Widget? logo, bool on, Future<void> Function() tap) => ChoiceChip(
        label: Text(label),
        avatar: logo == null ? null : ExcludeSemantics(child: logo),
        selected: on,
        showCheckmark: false,
        visualDensity: VisualDensity.compact,
        labelStyle: Theme.of(context).textTheme.labelMedium,
        side: BorderSide.none,
        backgroundColor: s.surface.withValues(alpha: 0.7),
        selectedColor: s.secondaryContainer,
        onSelected: (_) => _try(tap));
    return Semantics(
        container: true,
        label: tr('Show messages from'),
        child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
            child: Row(spacing: 6, children: [
              chip(tr('All'), null, _only == null, () => _filter(null)),
              for (final r in widget.rooms)
                chip(r.network?.name ?? r.title, switch (r.network) { final n? => NetworkLogo(n, size: 14), null => null },
                    _only == r.id, () => _filter(r)),
            ])));
  }

  Widget _retryMore() => Column(mainAxisSize: MainAxisSize.min, children: [
        Text(tr('Older messages couldn\'t be loaded.')),
        TextButton(onPressed: _more, child: Text(tr('Try again'))),
      ]);

  Widget _messages() {
    if (_timelines.isEmpty) return const Center(child: CircularProgressIndicator());
    final events = _events;
    // Bei einem Datum kann die Stelle unsichtbar sein, dann gilt die nächste sichtbare Nachricht.
    final focus = switch (_found) {
      null => null,
      final f when events.any((e) => e.eventId == f.eventId) => f.eventId,
      final f => events.where((e) => !e.originServerTs.isBefore(f.originServerTs)).lastOrNull?.eventId,
    };
    if (events.isEmpty) {
      return Center(
          child: _loadingMore
              ? const CircularProgressIndicator()
              : _moreFailed
                  ? _retryMore()
                  : Text(tr('No messages yet.')));
    }
    final many = widget.rooms.length > 1 && _only == null;
    final store = widget.account.store;
    final marks = {for (final b in store.bookmarks) b.event};
    final small = store.collapsed;
    final receipts = <String, ReadReceipts>{};
    final rows = groupMedia(events, _display);
    _notice(rows);
    final all = _entered || _found != null || _revealed >= rows.length;
    if (!all) WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(rows.length));
    Map<Key, int>? places;
    return ListView.builder(
      // Kommt unten eine Nachricht dazu, wandern die Zeilen mit, statt alle neu
      // aufgebaut zu werden und ihre Bilder neu zu laden.
      findChildIndexCallback: (k) => (places ??= {for (final (i, r) in rows.indexed) ValueKey(_rowId(r)): i})[k],
      controller: _scroll,
      reverse: true,
      padding: const EdgeInsets.symmetric(vertical: 8),
      // Rund um eine Fundstelle wird alles aufgebaut, damit sie anspringbar ist.
      // Sonst etwas mehr als üblich im Voraus, damit Bilder schon geladen sind,
      // wenn sie ins Bild kommen. Während der Chat hereinkommt, erst nur das
      // Sichtbare, damit der Übergang nicht stockt.
      scrollCacheExtent: ScrollCacheExtent.pixels(_found != null ? 20000 : _entered ? 1000 : 0),
      itemCount: !all ? _revealed : rows.length + (_loadingMore || _moreFailed ? 1 : 0),
      itemBuilder: (context, i) {
        if (i == rows.length) {
          return Padding(
              padding: const EdgeInsets.all(16),
              child: Center(child: _loadingMore ? const CircularProgressIndicator() : _retryMore()));
        }
        final row = rows[i];
        // Ein Stapel steht für sein ältestes Bild, das liegt auch vorn.
        final e = row.last;
        final older = i + 1 < rows.length ? rows[i + 1].first : null;
        final newDay = older == null || dayOf(older.originServerTs) != dayOf(e.originServerTs);
        final found = focus != null && row.any((x) => x.eventId == focus);
        final timeline = _timelines[e.room.id]!;
        final read = receipts[e.room.id] ??= ReadReceipts(timeline);
        final id = _rowId(row);
        final day = newDay ? dayLabel(e.originServerTs) : null;
        final first = newDay || older.senderId != e.senderId;
        final showNetwork = newDay || older.room.id != e.room.id;
        final bookmarked = row.any((x) => marks.contains(x.eventId));
        final private = canWritePrivately(e.room, e.senderId), canReply = e.room.can('reply');
        // Alles, wovon das Aussehen der Zeile abhängt.
        final from = <Object?>[
          for (final x in row) ...[
            x, x.status, x.redacted, read.read(x), read.answered(x), //
            for (final MapEntry(:key, :value) in (timeline.aggregatedEvents[x.eventId] ?? const {}).entries) ...[
              key,
              for (final y in value) ...[y, y.status, y.redacted],
            ],
          ],
          timeline, day, first, many, showNetwork, bookmarked, private, canReply, //
          e.room.isGroup, e.senderFromMemoryOrFallback.calcDisplayname(), _transcripts[e.eventId],
          small.contains(e.room.id), widget.theme.radius, widget.theme.bubble, widget.theme.accent, language,
        ];
        // Ein Zitat hängt auch an der zitierten Nachricht, die Fundstelle an den Farben der Liste.
        final keep = !found && e.inReplyToEventId() == null;
        if (keep) {
          if (_rows[id] case (final had, final widget) when listEquals(had, from)) return widget;
        }
        final content = Column(children: [
          if (day != null) _DayMark(day),
          ColoredBox(
              color: found ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.18) : Colors.transparent,
              child: MessageBubble(
                  event: e,
                  stack: row.length > 1 ? row.reversed.toList() : const [],
                  timeline: timeline,
                  receipts: read,
                  theme: widget.theme,
                  first: first,
                  showName: e.room.isGroup,
                  network: many ? e.room.network : null,
                  showNetwork: showNetwork,
                  transcript: _transcripts[e.eventId],
                  collapsed: small.contains(e.room.id),
                  bookmarked: bookmarked,
                  onName: private ? () => _private(e) : null,
                  onReply: canReply ? () => _startReply(e) : null,
                  onActions: () => _actions(e, stack: row.length > 1),
                  onOpen: () => _open(e),
                  onReact: _react)),
        ]);
        final built = Arriving(
            key: found ? _target : ValueKey(id), isNew: () => _fresh.remove(id), child: content);
        if (keep) _rows[id] = (from, built);
        return built;
      },
    );
  }

  void _reveal(int rows) {
    if (!mounted || _entered || _revealed >= rows) return;
    // Ist der Bildschirm voll, baut die Liste von selbst nichts weiter auf.
    final full = _scroll.hasClients && _scroll.position.maxScrollExtent > 0;
    setState(() => _revealed = full ? rows : math.min(rows, _revealed + _step));
  }

  /// Bleibt gleich, wenn eine eigene Nachricht beim Senden ihre endgültige Kennung bekommt.
  static String _rowId(List<Event> row) => row.last.transactionId ?? row.last.eventId.toString();

  /// Merkt sich, was seit dem letzten Aufbau unten dazukam. Nur das gleitet
  /// herein, nicht nachgeladener Verlauf und nicht viel auf einmal.
  void _notice(List<List<Event>> rows) {
    final before = _newest;
    _newest = rows.first.first;
    if (before == null || _found != null || !_atEnd.value) return;
    final added = rows.takeWhile((r) => r.last.originServerTs.isAfter(before.originServerTs)).map(_rowId).toList();
    if (added.length <= 3) _fresh.addAll(added.where((id) => !_rows.containsKey(id)));
  }
}

/// Lässt eine neue Zeile einmal von unten hereingleiten. Sind Animationen am
/// Gerät ausgeschaltet, ist sie sofort da.
class Arriving extends StatefulWidget {
  const Arriving({super.key, required this.isNew, required this.child});

  /// Wird einmal gefragt, wenn die Zeile zum ersten Mal erscheint.
  final bool Function() isNew;
  final Widget child;
  @override
  State<Arriving> createState() => _ArrivingState();
}

class _ArrivingState extends State<Arriving> with SingleTickerProviderStateMixin {
  late final _shown = AnimationController(vsync: this, duration: const Duration(milliseconds: 200), value: 1);
  late final _curve = CurvedAnimation(parent: _shown, curve: Curves.easeOutCubic);

  @override
  void initState() {
    super.initState();
    if (widget.isNew() && !WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations) {
      _shown.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _curve.dispose();
    _shown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: _curve,
      // Nach der Bewegung wird nichts mehr beschnitten, sonst fehlte der Schatten der Blase.
      builder: (_, child) => ClipRect(
          clipBehavior: _shown.isCompleted ? Clip.none : Clip.hardEdge,
          child: Align(alignment: Alignment.topCenter, heightFactor: _curve.value, child: child)),
      child: FadeTransition(opacity: _curve, child: widget.child));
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
