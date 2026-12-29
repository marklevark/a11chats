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
/// und nur aus dem, was schon auf dem Gerät liegt.
class QuietUnread extends ChangeNotifier {
  QuietUnread(this._client) {
    _sub = _client.onSync.stream.listen((s) {
      for (final MapEntry(key: id, value: room) in (s.rooms?.join ?? const <String, JoinedRoomUpdate>{}).entries) {
        if (room.timeline != null || (room.ephemeral ?? const []).any((e) => e.type == 'm.receipt')) _stale.add(id);
      }
    });
  }

  static const _most = 100;
  static const _none = (count: 0, more: false);

  final Client _client;
  late final StreamSubscription<SyncUpdate> _sub;
  final _known = <String, ({int count, bool more})>{};
  final _stale = <String>{}, _loading = <String>{};
  bool _disposed = false;

  /// [more] heißt, dass es noch mehr sein können, als auf dem Gerät liegen.
  ({int count, bool more}) of(Room r) {
    if (!r.muted) return (count: r.notificationCount, more: false);
    if (!_known.containsKey(r.id) || _stale.contains(r.id)) unawaited(_load(r));
    final own = _known[r.id] ?? _none;
    // Was vor dem Stummschalten ankam, kennt der Server noch.
    return own.count >= r.notificationCount ? own : (count: r.notificationCount, more: false);
  }

  bool has(Room r) => r.markedUnread || of(r).count > 0;

  Future<void> _load(Room r) async {
    if (!_loading.add(r.id)) return;
    _stale.remove(r.id);
    var found = _known[r.id] ?? _none;
    try {
      // Eine laufende Synchronisierung schreibt erst am Ende alles auf einmal. Darauf wartet die Transaktion.
      await _client.database.transaction(() async => found = await _count(r));
    } catch (e) {
      Logs().w('Unread messages could not be counted', e);
    } finally {
      _loading.remove(r.id);
    }
    if (_disposed) return;
    final before = _known[r.id] ?? _none;
    _known[r.id] = found;
    // Kam inzwischen etwas dazu, fragt die Zeile beim Neuzeichnen noch einmal.
    if (before != found || _stale.contains(r.id)) notifyListeners();
  }

  Future<({int count, bool more})> _count(Room r) async {
    final state = r.receiptState;
    final receipts = [
      for (final t in [state.global, ?state.mainThread]) ...[?t.latestOwnReceipt, ?t.ownPublic, ?t.ownPrivate],
    ];
    final read = {for (final x in receipts) '${x.eventId}'};
    final ids = await _client.database.getEventIdList(r);
    final at = ids.indexWhere((id) => read.contains('$id'));
    if (at == 0 || ids.isEmpty) return _none;
    final newer = at < 0 ? ids.length : at;
    // Liegt die gelesene Nachricht nicht auf dem Gerät, bleibt nur die Uhrzeit.
    final since = at < 0 ? receipts.fold(0, (n, x) => max(n, x.ts)) : 0;
    var count = 0;
    for (final e in await _client.database.getEventList(r, limit: min(newer, _most))) {
      if (!e.status.isSynced) continue;
      // Wer selbst schreibt, hat den Chat gelesen.
      if (e.senderId == _client.userID || e.originServerTs.millisecondsSinceEpoch <= since) return (count: count, more: false);
      if (_counts(e)) count++;
    }
    return (count: count, more: count > 0 && (newer > _most || at < 0 && r.prev_batch != null));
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
