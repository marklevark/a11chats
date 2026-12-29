import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart' show DateTimeRange;
import 'package:matrix/matrix.dart';

import '../chats/links.dart' show isShared;
import '../chats/media.dart' show isStickerImage;
import 'fuzzy.dart';
import 'history.dart';

enum Kind { any, media, files, links }

/// Klammern gehören nur zum Link, wenn sie darin auch wieder zugehen.
final linkPattern =
    RegExp(r'https?://(?:[^\s<>"()\[\]]|\([^\s<>"()\[\]]*\)|\[[^\s<>"()\[\]]*\])+', caseSensitive: false);

/// Der Link eines Treffers. Satzzeichen am Ende gehören zum Satz.
String linkOf(Match m) => m[0]!.replaceFirst(RegExp(r'''[.,;:!?'*_~]+$'''), '');

bool isKind(Event e, Kind kind) => switch (kind) {
      Kind.any => true,
      Kind.media => e.hasAttachment && !isStickerImage(e) && (e.messageType == MessageTypes.Image || e.messageType == MessageTypes.Video),
      Kind.files => e.hasAttachment && e.messageType == MessageTypes.File,
      Kind.links => !e.hasAttachment && linkPattern.hasMatch(e.text),
    };

/// Ein Treffer. Die Nachricht dazu entsteht erst, wenn sie gezeigt wird.
class Hit {
  Hit(this.room, this.id, this.at, this.score, Event Function() event) : _make = event;
  final Room room;
  final String id;
  final int at;

  /// 0 bei wörtlichen Treffern, sonst die Zahl der Tippfehler.
  final int score;
  final Event Function() _make;
  late final Event event = _make();
}

/// Suche in allen Nachrichten. Der Server kennt nur Verschlüsseltes, deshalb
/// sucht die App selbst: erst in [History] auf dem Gerät, dann im Verlauf des Servers.
class MessageSearch extends ChangeNotifier {
  MessageSearch(this.history, this.rooms, String query, {this.range, this.kind = Kind.any, this.page})
      : _query = Fuzzy(query) {
    history.hold();
  }
  final History history;
  final List<Room> rooms;
  final Fuzzy _query;

  /// Nur Nachrichten dieser Tage, beide eingeschlossen.
  final DateTimeRange? range;
  final Kind kind;

  /// So viele Treffer vom Server auf einmal, danach wartet die Suche auf [more].
  final int? page;
  late int _wanted = page ?? 0;
  Completer<void>? _paused;

  final _hits = <Hit>[];
  final _ids = <String>{};
  bool _sorted = true;
  Timer? _soon;
  int done = 0;
  bool running = true;
  bool _stopped = false;

  /// Wie lange zuletzt am Stück gerechnet wurde.
  final _busy = Stopwatch()..start();

  /// Wörtliche Treffer zuerst, dann ähnliche, jeweils die neuesten oben.
  List<Hit> get hits {
    if (!_sorted) {
      _hits.sort((a, b) => (a.score == 0) != (b.score == 0) ? (a.score == 0 ? -1 : 1) : b.at.compareTo(a.at));
      _sorted = true;
    }
    return _hits;
  }

  bool get paused => _paused != null;

  late final int? _start = range?.start.millisecondsSinceEpoch;
  late final DateTime? _until =
      switch (range) { final r? => DateTime(r.end.year, r.end.month, r.end.day + 1), _ => null };

  Hit? _entry(Room room, Entry e) {
    if (e.removed || kind != Kind.any && e.kind != kind) return null;
    // Erst hier statt im Index, damit es auch für schon Eingelesenes gilt.
    if (kind == Kind.media && isShared(e.event(room))) return null;
    if (_start case final start? when e.at < start || e.at >= _until!.millisecondsSinceEpoch) return null;
    final s = _query.isEmpty ? 0 : _query.scoreFolded(e.folded);
    return s == null ? null : Hit(room, e.id, e.at, s, () => e.event(room));
  }

  Hit? _event(Event e) {
    if (e.redacted || e.type != EventTypes.Message || e.relationshipType == RelationshipTypes.edit) return null;
    if (range case final r? when e.originServerTs.isBefore(r.start) || !e.originServerTs.isBefore(_until!)) return null;
    if (!isKind(e, kind) || kind == Kind.media && isShared(e)) return null;
    final s = _query.score(e.text);
    return s == null ? null : Hit(e.room, e.eventId.toString(), e.originServerTs.millisecondsSinceEpoch, s, () => e);
  }

  Future<void> run() async {
    final sorted = [
      for (final r in rooms)
        if (range == null || !r.latestEventReceivedTime.isBefore(range!.start)) r
    ]..sort((a, b) => b.latestEventReceivedTime.compareTo(a.latestEventReceivedTime));
    done = rooms.length - sorted.length;
    // Erst alles, was schon auf dem Gerät liegt. Das geht schnell und reicht meistens.
    final rest = <(Room, RoomLog, int)>[];
    await _each(sorted, (room) async {
      final log = await history.open(room);
      try {
        await history.catchUp(room);
      } catch (e) {
        // Ohne Verbindung zählt, was da ist.
        Logs().w('Search index not up to date', e);
      }
      final seen = await _scan(room, log, 0);
      log.complete ? done++ : rest.add((room, log, seen));
    });
    await _each(rest, (r) async {
      final (room, log, seen) = r;
      await _pause();
      try {
        range == null ? await _older(room, log, seen) : await _between(room);
      } finally {
        done++;
      }
    });
    running = false;
    _changed();
  }

  /// Mehrere Chats gleichzeitig. Ein Fehler in einem hält die anderen nicht auf.
  Future<void> _each<T>(List<T> all, Future<void> Function(T) work) async {
    final queue = [...all];
    Future<void> worker() async {
      while (queue.isNotEmpty && !_stopped) {
        try {
          await work(queue.removeAt(0));
        } catch (e) {
          Logs().w('Search in one chat failed', e);
        }
        _changed();
      }
    }

    await Future.wait([for (var i = 0; i < 4; i++) worker()]);
  }

  /// Durchsucht den Index ab [from] und sagt, wie weit er reichte.
  Future<int> _scan(Room room, RoomLog log, int from) async {
    var i = from;
    for (; i < log.list.length && !_stopped; i++) {
      if (_entry(room, log.list[i]) case final hit?) _add(hit);
      if (i % 64 == 0 && _busy.elapsedMilliseconds > 8) {
        // Zwischendurch zeichnen lassen, sonst ruckelt das Tippen.
        await Future<void>.delayed(Duration.zero);
        _busy.reset();
      }
    }
    return i;
  }

  Future<void> _older(Room room, RoomLog log, int seen) async {
    for (var page = 1; !_stopped; page++) {
      final more = await history.extend(room, save: page % 5 == 0);
      seen = await _scan(room, log, seen);
      if (!more) return;
      await _pause();
    }
  }

  /// Nur der gesuchte Zeitraum, solange der Index nicht so weit reicht.
  Future<void> _between(Room room) async {
    var next = await _jump(room, _until!);
    while (next != null && !_stopped) {
      final r = await room.searchEvents(searchFunc: (e) => _event(e) != null, nextBatch: next, limit: 500);
      for (final e in r.events) {
        if (_event(e) case final hit?) _add(hit);
      }
      _changed();
      await _pause();
      if (r.searchedUntil?.isBefore(range!.start) ?? false) return;
      next = r.nextBatch;
    }
  }

  /// Stelle im Verlauf kurz vor [at], damit nicht alles Neuere geladen werden muss.
  Future<String?> _jump(Room room, DateTime at) async {
    final e = await eventAt(room, at, Direction.b);
    if (e == null) return null;
    return (await room.client.getEventContext(room.id, EventId(e), limit: 0)).end;
  }

  Future<void> _pause() async {
    if (page == null || _hits.length < _wanted || _stopped) return;
    if (_paused == null) {
      _paused = Completer();
      _changed();
    }
    await _paused!.future;
  }

  void more() {
    final p = _paused;
    if (p == null) return;
    _wanted = _hits.length + page!;
    _paused = null;
    p.complete();
    notifyListeners();
  }

  void _add(Hit hit) {
    if (!_ids.add(hit.id)) return;
    _hits.add(hit);
    _sorted = false;
    _changed();
  }

  /// Viele kleine Änderungen werden zu einer.
  void _changed() {
    if (_stopped) return;
    _soon ??= Timer(const Duration(milliseconds: 60), () {
      _soon = null;
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _stopped = true;
    _soon?.cancel();
    _paused?.complete();
    history.release();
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
