import 'dart:math';

import 'package:matrix/matrix.dart';

import 'networks.dart';

/// Bis wohin ein Chat gelesen ist, festgehalten in dem Moment, in dem er geöffnet wird.
class ReadUpTo {
  ReadUpTo._(this.room, this._read, this._since, this._count);

  /// Null, wenn es nichts Ungelesenes gibt. In stummen Chats zählt der Server nicht,
  /// dort zeigt sich das erst mit [after].
  static ReadUpTo? of(Room r) {
    if (r.notificationCount == 0 && !r.muted) return null;
    final state = r.receiptState;
    final receipts = [
      for (final t in [state.global, ?state.mainThread]) ...[?t.latestOwnReceipt, ?t.ownPublic, ?t.ownPrivate],
    ];
    if (receipts.isEmpty && r.notificationCount == 0) return null;
    return ReadUpTo._(r, {for (final x in receipts) '${x.eventId}'}, receipts.fold(0, (n, x) => max(n, x.ts)), r.notificationCount);
  }

  final Room room;
  final Set<String> _read;
  final int _count;

  /// Uhrzeit der letzten Lesebestätigung.
  int _since;

  /// Liegt die gelesene Nachricht auf dem Gerät, zählt nur ihre Stelle, nicht die Uhrzeit.
  Future<void> locate() async {
    final ids = await room.client.database.getEventIdList(room);
    if (ids.any((id) => _read.contains('$id'))) _since = 0;
  }

  /// Ungelesenes aus [events], neueste zuerst. [reached] heißt, dass davor nur noch Gelesenes kommt.
  ({List<Event> unread, bool reached}) after(Iterable<Event> events, bool Function(Event) counts) {
    final unread = <Event>[];
    for (final e in events) {
      if (!e.status.isSynced) continue;
      // Wer selbst schreibt, hat den Chat gelesen.
      if (e.senderId == room.client.userID ||
          _read.contains('${e.eventId}') ||
          e.originServerTs.millisecondsSinceEpoch <= _since) {
        return (unread: unread, reached: true);
      }
      if (!e.redacted && counts(e)) unread.add(e);
      // Ohne Lesebestätigung bleibt nur, was der Server gezählt hat.
      if (_read.isEmpty && unread.length >= _count) return (unread: unread, reached: true);
    }
    return (unread: unread, reached: false);
  }
}
