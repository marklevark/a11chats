import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:matrix/matrix.dart';

/// Suche in allen Nachrichten. Der Server kennt nur Verschlüsseltes, deshalb
/// sucht die App selbst: erst im Gerätespeicher, dann im Verlauf des Servers.
class MessageSearch extends ChangeNotifier {
  MessageSearch(this.rooms, this.query);
  final List<Room> rooms;
  final String query;
  final hits = <Event>[];
  int done = 0;
  bool running = true;
  bool _stopped = false;

  Future<void> run() async {
    final words = query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    bool match(Event e) {
      if (e.redacted || e.relationshipType == RelationshipTypes.edit) return false;
      final body = e.body.toLowerCase();
      return (e.type == EventTypes.Message) && words.every(body.contains);
    }

    final queue = [...rooms]..sort((a, b) => b.latestEventReceivedTime.compareTo(a.latestEventReceivedTime));
    Future<void> worker() async {
      while (queue.isNotEmpty && !_stopped) {
        final room = queue.removeAt(0);
        try {
          await _local(room, match);
          String? next = room.prev_batch;
          while (next != null && !_stopped) {
            final r = await room.searchEvents(searchFunc: match, nextBatch: next, limit: 500);
            if (_stopped) return;
            _add(r.events);
            next = r.nextBatch;
          }
        } catch (e) {
          Logs().w('Suche in einem Chat fehlgeschlagen', e);
        }
        done++;
        if (!_stopped) notifyListeners();
      }
    }

    await Future.wait([for (var i = 0; i < 4; i++) worker()]);
    running = false;
    if (!_stopped) notifyListeners();
  }

  /// Was schon auf dem Gerät liegt. Auf einem neuen Gerät ist es teils noch
  /// verschlüsselt und wird hier nachgeholt.
  Future<void> _local(Room room, bool Function(Event) match) async {
    const page = 200;
    for (var start = 0; !_stopped; start += page) {
      final events = await room.client.database.getEventList(room, start: start, limit: page);
      final found = <Event>[];
      for (var e in events) {
        if (_stopped) return;
        if (e.type == EventTypes.Encrypted) {
          e = await room.client.encryption
                  ?.decryptRoomEvent(e, waitForKeyBackupAndRetry: true, store: true, updateType: EventUpdateType.history) ??
              e;
        }
        if (match(e)) found.add(e);
      }
      if (_stopped) return;
      _add(found);
      if (events.length < page) return;
    }
  }

  void _add(List<Event> found) {
    for (final e in found) {
      if (!hits.any((h) => h.eventId == e.eventId)) hits.add(e);
    }
    hits.sort((a, b) => b.originServerTs.compareTo(a.originServerTs));
    notifyListeners();
  }

  @override
  void dispose() {
    _stopped = true;
    super.dispose();
  }
}
