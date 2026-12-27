import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart' show DateTimeRange;
import 'package:matrix/matrix.dart';

import '../chats/media.dart' show isStickerImage;
import 'fuzzy.dart';

enum Kind { any, media, files, links }

/// Klammern gehören nur zum Link, wenn sie darin auch wieder zugehen.
final linkPattern =
    RegExp(r'https?://(?:[^\s<>"()\[\]]|\([^\s<>"()\[\]]*\)|\[[^\s<>"()\[\]]*\])+', caseSensitive: false);

bool isKind(Event e, Kind kind) => switch (kind) {
      Kind.any => true,
      Kind.media => e.hasAttachment && !isStickerImage(e) && (e.messageType == MessageTypes.Image || e.messageType == MessageTypes.Video),
      Kind.files => e.hasAttachment && e.messageType == MessageTypes.File,
      Kind.links => !e.hasAttachment && linkPattern.hasMatch(e.text),
    };

/// Suche in allen Nachrichten. Der Server kennt nur Verschlüsseltes, deshalb
/// sucht die App selbst: erst im Gerätespeicher, dann im Verlauf des Servers.
class MessageSearch extends ChangeNotifier {
  MessageSearch(this.rooms, String query, {this.range, this.kind = Kind.any, this.page}) : _query = Fuzzy(query);
  final List<Room> rooms;
  final Fuzzy _query;

  /// Nur Nachrichten dieser Tage, beide eingeschlossen.
  final DateTimeRange? range;
  final Kind kind;

  /// So viele Treffer auf einmal, danach wartet die Suche auf [more].
  final int? page;
  late int _wanted = page ?? 0;
  Completer<void>? _paused;

  final hits = <Event>[];
  final _scores = <String, int>{};
  int done = 0;
  bool running = true;
  bool _stopped = false;

  bool get paused => _paused != null;
  bool isExact(Event e) => (_scores[e.eventId] ?? 0) == 0;

  DateTime? get _until => switch (range) { final r? => DateTime(r.end.year, r.end.month, r.end.day + 1), _ => null };

  bool _match(Event e) {
    if (e.redacted || e.type != EventTypes.Message || e.relationshipType == RelationshipTypes.edit) return false;
    if (range case final r? when e.originServerTs.isBefore(r.start) || !e.originServerTs.isBefore(_until!)) return false;
    if (!isKind(e, kind)) return false;
    final s = _query.score(e.text);
    if (s == null) return false;
    _scores[e.eventId] = s;
    return true;
  }

  Future<void> run() async {
    final queue = [
      for (final r in rooms)
        if (range == null || !r.latestEventReceivedTime.isBefore(range!.start)) r
    ]..sort((a, b) => b.latestEventReceivedTime.compareTo(a.latestEventReceivedTime));
    done = rooms.length - queue.length;
    Future<void> worker() async {
      while (queue.isNotEmpty && !_stopped) {
        final room = queue.removeAt(0);
        try {
          await _room(room);
        } catch (e) {
          Logs().w('Search in one chat failed', e);
        }
        done++;
        if (!_stopped) notifyListeners();
      }
    }

    await Future.wait([for (var i = 0; i < 4; i++) worker()]);
    running = false;
    if (!_stopped) notifyListeners();
  }

  Future<void> _room(Room room) async {
    String? next;
    if (range == null) {
      await _local(room);
      next = room.prev_batch;
    } else {
      next = await _jump(room, _until!);
    }
    while (next != null && !_stopped) {
      final r = await room.searchEvents(searchFunc: _match, nextBatch: next, limit: 500);
      if (_stopped) return;
      _add(r.events);
      await _pause();
      if (range != null && (r.searchedUntil?.isBefore(range!.start) ?? false)) return;
      next = r.nextBatch;
    }
  }

  /// Stelle im Verlauf kurz vor [at], damit nicht alles Neuere geladen werden muss.
  Future<String?> _jump(Room room, DateTime at) async {
    final e = await eventAt(room, at, Direction.b);
    if (e == null) return null;
    return (await room.client.getEventContext(room.id, EventId(e), limit: 0)).end;
  }

  /// Was schon auf dem Gerät liegt. Auf einem neuen Gerät ist es teils noch
  /// verschlüsselt und wird hier nachgeholt.
  Future<void> _local(Room room) async {
    const count = 200;
    for (var start = 0; !_stopped; start += count) {
      final events = await room.client.database.getEventList(room, start: start, limit: count);
      final found = <Event>[];
      for (var e in events) {
        if (_stopped) return;
        if (e.type == EventTypes.Encrypted) {
          e = await room.client.encryption
                  ?.decryptRoomEvent(e, waitForKeyBackupAndRetry: true, store: true, updateType: EventUpdateType.history) ??
              e;
        }
        if (_match(e)) found.add(e);
      }
      if (_stopped) return;
      _add(found);
      await _pause();
      if (events.length < count) return;
    }
  }

  Future<void> _pause() async {
    if (page == null || hits.length < _wanted || _stopped) return;
    await (_paused ??= Completer()).future;
  }

  void more() {
    final p = _paused;
    if (p == null) return;
    _wanted = hits.length + page!;
    _paused = null;
    p.complete();
    notifyListeners();
  }

  void _add(List<Event> found) {
    if (found.isEmpty) return;
    final known = {for (final h in hits) h.eventId};
    hits.addAll(found.where((e) => known.add(e.eventId)));
    // Wörtliche Treffer zuerst, dann ähnliche, jeweils die neuesten oben.
    hits.sort((a, b) => isExact(a) != isExact(b)
        ? (isExact(a) ? -1 : 1)
        : b.originServerTs.compareTo(a.originServerTs));
    notifyListeners();
  }

  @override
  void dispose() {
    _stopped = true;
    _paused?.complete();
    super.dispose();
  }
}

/// Nachricht, die [at] in dieser Richtung am nächsten liegt.
Future<String?> eventAt(Room room, DateTime at, Direction dir) async {
  try {
    return (await room.client.getEventByTimestamp(room.id, at.millisecondsSinceEpoch, dir)).eventId;
  } on MatrixException catch (e) {
    if (e.error == MatrixError.M_NOT_FOUND) return null;
    rethrow;
  }
}
