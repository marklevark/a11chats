import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:matrix/matrix.dart';

import 'networks.dart';

/// Das Emoji einer Reaktion. Eigene Emojis von Telegram und Discord sind eine mxc-Adresse.
String? reactionKey(Event e) => e.content.tryGetMap<String, Object?>('m.relates_to')?.tryGet<String>('key');

/// Die neueste Reaktion auf die letzte Nachricht jedes Chats, für die Chatliste.
///
/// Für das SDK ist eine Reaktion keine letzte Nachricht. Das bleibt so, sonst würde ein Chat
/// durch jede Reaktion nach oben rücken und als ungelesen gelten. Gelesen wird erst, wenn eine
/// Zeile danach fragt, und nur aus dem, was schon auf dem Gerät liegt.
class LastReactions extends ChangeNotifier {
  LastReactions(this._client) {
    _sub = _client.onSync.stream.listen((s) {
      for (final MapEntry(key: id, value: room) in (s.rooms?.join ?? const <String, JoinedRoomUpdate>{}).entries) {
        final events = room.timeline?.events ?? const [];
        if (events.any((e) => e.type == EventTypes.Reaction || e.type == EventTypes.Redaction)) _stale.add(id);
      }
    });
  }

  final Client _client;
  late final StreamSubscription<SyncUpdate> _sub;
  final _known = <String, ({String on, Event? reaction})>{};
  final _stale = <String>{}, _loading = <String>{};
  bool _disposed = false;

  /// Nach einer Bearbeitung hängen die Reaktionen weiter an der ursprünglichen Nachricht.
  static String? _target(Room r) => switch (r.lastEvent) {
        final e? when !e.redacted => '${e.relationshipType == RelationshipTypes.edit ? e.relationshipEventId ?? e.eventId : e.eventId}',
        _ => null,
      };

  Event? of(Room r) {
    final on = _target(r);
    if (on == null) return null;
    final known = _known[r.id];
    if (known?.on != on || _stale.contains(r.id)) unawaited(_load(r, on));
    return known?.on == on ? known?.reaction : null;
  }

  Future<void> _load(Room r, String on) async {
    if (!_loading.add(r.id)) return;
    _stale.remove(r.id);
    Event? found;
    try {
      var events = const <Event>[];
      // Eine laufende Synchronisierung schreibt erst am Ende alles auf einmal. Darauf wartet die Transaktion.
      await _client.database.transaction(() async => events = await _client.database.getEventList(r, limit: 30));
      found = events
          .where((e) =>
              e.type == EventTypes.Reaction &&
              !e.redacted &&
              !e.status.isError &&
              '${e.relationshipEventId}' == on &&
              reactionKey(e) != null)
          .firstOrNull;
      // Ohne das stünde in Gruppen statt des Namens die interne Kennung.
      if (found != null && r.isGroup && found.senderId != _client.userID) await found.fetchSenderUser().timeout(const Duration(seconds: 5));
    } catch (e) {
      Logs().w('Reaction could not be read', e);
    } finally {
      _loading.remove(r.id);
    }
    if (_disposed) return;
    final before = _known[r.id]?.reaction?.eventId;
    _known[r.id] = (on: on, reaction: found);
    // Kam inzwischen etwas dazu, fragt die Zeile beim Neuzeichnen noch einmal.
    if (before != found?.eventId || _stale.contains(r.id) || _target(r) != on) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _sub.cancel();
    super.dispose();
  }
}
