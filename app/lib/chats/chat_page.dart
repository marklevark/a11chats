import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:matrix/matrix.dart';
import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/networks.dart';
import '../theme.dart';
import 'avatar.dart';
import 'bubble.dart';

/// Nachrichten, die im Verlauf eine eigene Zeile bekommen.
bool isVisible(Event e) {
  final rel = e.relationshipType;
  if (rel == RelationshipTypes.edit || rel == RelationshipTypes.reaction) return false;
  return e.type == EventTypes.Message ||
      e.type == EventTypes.Encrypted ||
      e.type == EventTypes.Sticker ||
      e.type.contains('poll.start');
}

class ChatPage extends StatefulWidget {
  const ChatPage({super.key, required this.room, required this.theme, this.embedded = false});
  final Room room;
  final ThemeSettings theme;
  final bool embedded;
  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _input = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  Timeline? _timeline;
  Event? _reply;
  Event? _edit;
  bool _loadingMore = false;
  bool _typing = false;
  String? _lastRead;

  Room get _room => widget.room;

  @override
  void initState() {
    super.initState();
    _load();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 600) _more();
    });
    _input.addListener(_onInput);
  }

  @override
  void dispose() {
    _timeline?.cancelSubscriptions();
    if (_typing) _room.setTyping(false).ignore();
    _input.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final t = await _room.getTimeline(onUpdate: () {
      if (!mounted) return;
      setState(() {});
      _markRead();
    });
    if (!mounted) return t.cancelSubscriptions();
    setState(() => _timeline = t);
    t.requestKeys(onlineKeyBackupOnly: false);
    _markRead();
    if (t.events.where(isVisible).length < 20) await _more();
  }

  Future<void> _more() async {
    final t = _timeline;
    if (t == null || _loadingMore || !t.canRequestHistory) return;
    setState(() => _loadingMore = true);
    try {
      await t.requestHistory(historyCount: 50);
    } catch (_) {
      // Beim nächsten Scrollen erneut versuchen.
    }
    if (mounted) setState(() => _loadingMore = false);
  }

  void _markRead() {
    if (WidgetsBinding.instance.lifecycleState case final s? when s != AppLifecycleState.resumed) return;
    final last = _timeline?.events.where((e) => e.status.isSynced).firstOrNull;
    if (last == null || last.eventId == _lastRead) return;
    _lastRead = last.eventId;
    _room.setReadMarker(EventId(last.eventId), mRead: last.eventId).ignore();
    if (_room.markedUnread) _room.markUnread(false).ignore();
  }

  void _onInput() {
    final typing = _input.text.trim().isNotEmpty && _edit == null;
    if (typing != _typing) {
      _typing = typing;
      _room.setTyping(typing, timeout: 20000).ignore();
    }
    setState(() {});
  }

  void _fail([Object? _]) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Senden fehlgeschlagen. Bitte erneut versuchen.')));
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    final reply = _reply, edit = _edit;
    _input.clear();
    setState(() => _reply = _edit = null);
    try {
      await _room.sendTextEvent(text,
          inReplyTo: reply, editEventId: edit == null ? null : EventId(edit.eventId), parseCommands: false);
    } catch (e) {
      _fail(e);
    }
  }

  Future<void> _attach() async {
    const limit = 95 * 1024 * 1024; // Grenze des Cloudflare-Tunnels, mit Reserve
    for (final f in await FilePicker.pickFiles()) {
      try {
        if ((await f.length() ?? 0) > limit) {
          if (mounted) {
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text('${f.name} ist zu groß. Höchstens 95 MB pro Datei.')));
          }
          continue;
        }
        await _room.sendFileEvent(MatrixFile.fromMimeType(bytes: await f.readAsBytes(), name: f.name),
            inReplyTo: _reply);
        if (mounted) setState(() => _reply = null);
      } catch (e) {
        _fail(e);
      }
    }
  }

  Future<void> _actions(Event e) async {
    final own = e.senderId == _room.client.userID;
    final display = e.getDisplayEvent(_timeline!);
    await showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (c) {
          Widget item(IconData i, String t, VoidCallback f) => ListTile(
              leading: Icon(i),
              title: Text(t),
              onTap: () {
                Navigator.pop(c);
                f();
              });
          return SafeArea(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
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
            if (e.status.isError) item(Icons.refresh, 'Erneut senden', () => e.sendAgain().catchError((Object x) => null)),
            item(Icons.reply, 'Antworten', () => _startReply(e)),
            if (display.messageType == MessageTypes.Text)
              item(Icons.copy_outlined, 'Kopieren',
                  () => Clipboard.setData(ClipboardData(text: display.plaintextBody))),
            if (own && display.messageType == MessageTypes.Text)
              item(Icons.edit_outlined, 'Bearbeiten', () {
                setState(() => (_edit = e, _reply = null));
                _input.text = display.plaintextBody;
                _focus.requestFocus();
              }),
            if (e.canRedact && own)
              item(Icons.delete_outline, 'Für alle löschen',
                  () => e.redactEvent().then<void>((_) {}).catchError((Object x) => _fail(x))),
          ]));
        });
  }

  void _startReply(Event e) {
    setState(() => (_reply = e, _edit = null));
    _focus.requestFocus();
  }

  Future<void> _react(Event e, String emoji) async {
    try {
      final mine = e
          .aggregatedEvents(_timeline!, RelationshipTypes.reaction)
          .where((r) => r.senderId == _room.client.userID && reactionKey(r) == emoji)
          .firstOrNull;
      mine != null ? await mine.redactEvent() : await _room.sendReaction(EventId(e.eventId), emoji);
    } catch (x) {
      _fail(x);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final net = _room.network;
    final typing = _room.typingUsers;
    final sub = typing.isNotEmpty ? 'schreibt …' : net?.name ?? '';
    return Scaffold(
      appBar: AppBar(
          automaticallyImplyLeading: !widget.embedded,
          titleSpacing: widget.embedded ? 16 : 0,
          title: Row(children: [
            A11Avatar(client: _room.client, name: _room.title, uri: _room.avatar, size: 38),
            const SizedBox(width: 12),
            Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_room.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.textTheme.titleMedium),
              if (sub.isNotEmpty) Text(sub, style: t.textTheme.bodySmall),
            ])),
          ])),
      body: ColoredBox(
        color: t.colorScheme.surfaceContainerLow,
        child: Column(children: [Expanded(child: _messages()), _composer(t)]),
      ),
    );
  }

  Widget _messages() {
    final tl = _timeline;
    if (tl == null) return const Center(child: CircularProgressIndicator());
    final events = tl.events.where(isVisible).toList();
    if (events.isEmpty && !_loadingMore) return const Center(child: Text('Noch keine Nachrichten.'));
    return SelectionArea(
      child: ListView.builder(
        controller: _scroll,
        reverse: true,
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: events.length + (_loadingMore ? 1 : 0),
        itemBuilder: (context, i) {
          if (i == events.length) {
            return const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()));
          }
          final e = events[i];
          final older = i + 1 < events.length ? events[i + 1] : null;
          final newDay = older == null || dayOf(older.originServerTs) != dayOf(e.originServerTs);
          return Column(key: ValueKey(e.transactionId ?? e.eventId), children: [
            if (newDay) _DayMark(dayLabel(e.originServerTs)),
            MessageBubble(
                event: e,
                timeline: tl,
                theme: widget.theme,
                first: newDay || older.senderId != e.senderId,
                showName: _room.isGroup,
                onReply: () => _startReply(e),
                onActions: () => _actions(e),
                onReact: (k) => _react(e, k)),
          ]);
        },
      ),
    );
  }

  Widget _composer(ThemeData t) {
    final quote = _edit ?? _reply;
    final canSend = _input.text.trim().isNotEmpty;
    if (!_room.canSendDefaultMessages) {
      return const SafeArea(
          top: false, child: Padding(padding: EdgeInsets.all(16), child: Text('Hier kannst du nicht schreiben.')));
    }
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
        child: Column(children: [
          if (quote != null)
            Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 0, 6),
                child: Row(children: [
                  Icon(_edit != null ? Icons.edit_outlined : Icons.reply, size: 20, color: t.colorScheme.primary),
                  const SizedBox(width: 10),
                  Expanded(child: Text(preview(quote), maxLines: 1, overflow: TextOverflow.ellipsis)),
                  IconButton(
                      tooltip: 'Abbrechen',
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        if (_edit != null) _input.clear();
                        setState(() => _reply = _edit = null);
                      }),
                ])),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            IconButton(tooltip: 'Datei anhängen', onPressed: _attach, icon: const Icon(Icons.attach_file)),
            Expanded(
                child: CallbackShortcuts(
                    bindings: {const SingleActivator(LogicalKeyboardKey.enter): _send},
                    child: TextField(
                        controller: _input,
                        focusNode: _focus,
                        minLines: 1,
                        maxLines: 6,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                            hintText: 'Nachricht',
                            isDense: true,
                            filled: true,
                            fillColor: t.colorScheme.surface,
                            border:
                                OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none))))),
            const SizedBox(width: 6),
            IconButton.filled(
                tooltip: 'Senden', onPressed: canSend ? _send : null, icon: const Icon(Icons.arrow_upward)),
          ]),
        ]),
      ),
    );
  }
}

class _DayMark extends StatelessWidget {
  const _DayMark(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(text,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)));
}
