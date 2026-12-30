import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:matrix/matrix.dart';

import 'format.dart';
import 'networks.dart';

/// Ungelesene Nachrichten in stummen Chats, für die Chatliste.
///
/// Der Server zählt nur, was auch gemeldet wird, für stumme Chats also nichts. Hier zählt die
/// App selbst ab der letzten Lesebestätigung. Gelesen wird erst, wenn eine Zeile danach fragt,
/// und zwar aus dem, was schon auf dem Gerät liegt. Nur wenn das nach einer Lücke nicht bis zur
/// gelesenen Nachricht reicht, fragt die App den Server nach dem Stück davor.
class QuietUnread extends ChangeNotifier {
  QuietUnread(this._client) {
    _sub = _client.onSync.stream.listen((s) {
      for (final MapEntry(key: id, value: room) in (s.rooms?.join ?? const <String, JoinedRoomUpdate>{}).entries) {
        if (room.timeline != null || (room.ephemeral ?? const []).any((e) => e.type == 'm.receipt')) _stale.add(id);
      }
    });
  }

  /// Ab hier steht nur noch „9+“ da, weiter zählt die App deshalb nicht.
  static const _enough = 10;
  static const _page = 100;

  /// Die Zahl, wie sie an einem Chat steht.
  static String label(int count) => count < _enough ? '$count' : '${_enough - 1}+';

  final Client _client;
  late final StreamSubscription<SyncUpdate> _sub;
  final _known = <String, int>{};
  final _stale = <String>{}, _loading = <String>{};
  bool _disposed = false;

  /// In stummen Chats höchstens [_enough].
  int of(Room r) {
    if (!r.muted) return r.notificationCount;
    if (!_known.containsKey(r.id) || _stale.contains(r.id)) unawaited(_load(r));
    // Was vor dem Stummschalten ankam, kennt der Server noch.
    return max(_known[r.id] ?? 0, r.notificationCount);
  }

  bool has(Room r) => r.markedUnread || of(r) > 0;

  Future<void> _load(Room r) async {
    if (!_loading.add(r.id)) return;
    _stale.remove(r.id);
    var found = _known[r.id] ?? 0;
    try {
      // Eine laufende Synchronisierung schreibt erst am Ende alles auf einmal. Darauf wartet die Transaktion.
      late ({int count, Future<int> Function()? rest}) own;
      await _client.database.transaction(() async => own = await _count(r));
      found = own.count;
      if (own.rest case final rest?) {
        // Bis der Server antwortet, steht da, was schon sicher ist.
        if (!_disposed && !_known.containsKey(r.id)) {
          _known[r.id] = found;
          notifyListeners();
        }
        found = await rest().timeout(const Duration(seconds: 15));
      }
    } catch (e) {
      Logs().w('Unread messages could not be counted', e);
    } finally {
      _loading.remove(r.id);
    }
    if (_disposed) return;
    final before = _known[r.id] ?? 0;
    _known[r.id] = found;
    // Kam inzwischen etwas dazu, fragt die Zeile beim Neuzeichnen noch einmal.
    if (before != found || _stale.contains(r.id)) notifyListeners();
  }

  /// [rest] zählt auf dem Server weiter, wenn die Nachrichten auf dem Gerät nicht reichen.
  Future<({int count, Future<int> Function()? rest})> _count(Room r) async {
    final state = r.receiptState;
    final receipts = [
      for (final t in [state.global, ?state.mainThread]) ...[?t.latestOwnReceipt, ?t.ownPublic, ?t.ownPrivate],
    ];
    final read = {for (final x in receipts) '${x.eventId}'};
    final ids = await _client.database.getEventIdList(r);
    final at = ids.indexWhere((id) => read.contains('$id'));
    if (at == 0 || ids.isEmpty) return (count: 0, rest: null);
    final newer = at < 0 ? ids.length : at;
    // Liegt die gelesene Nachricht nicht auf dem Gerät, bleibt nur die Uhrzeit.
    final since = at < 0 ? receipts.fold(0, (n, x) => max(n, x.ts)) : 0;
    var count = 0;
    // Wahr, sobald ältere Nachrichten nichts mehr ändern.
    bool settled(Event e) {
      // Wer selbst schreibt, hat den Chat gelesen.
      if (e.senderId == _client.userID ||
          read.contains('${e.eventId}') ||
          e.originServerTs.millisecondsSinceEpoch <= since) {
        return true;
      }
      if (_counts(e)) count++;
      return count >= _enough;
    }

    for (final e in await _client.database.getEventList(r, limit: min(newer, _page))) {
      if (e.status.isSynced && settled(e)) return (count: count, rest: null);
    }
    final from = r.prev_batch;
    if (count == 0 || at >= 0 || newer > _page || from == null) return (count: count, rest: null);
    return (
      count: count,
      rest: () async {
        final part = await _client.getRoomEvents(RoomId(r.id), Direction.b, from: from, limit: _page);
        part.chunk.map((m) => Event.fromMatrixEvent(m, r)).any(settled);
        return count;
      }
    );
  }

  /// Dasselbe, was in anderen Chats eine Meldung wäre.
  static bool _counts(Event e) =>
      !e.redacted &&
      e.relationshipType != RelationshipTypes.edit &&
      e.relationshipType != RelationshipTypes.reaction &&
      preview(e).isNotEmpty;

  @override
  void dispose() {
    _disposed = true;
    _sub.cancel();
    super.dispose();
  }
}
