import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:matrix/matrix.dart' show Room;
import 'package:shared_preferences/shared_preferences.dart';

/// Angefangener Text und worauf er antwortet.
typedef Draft = ({String text, String? replyRoom, String? replyEvent});

/// Angefangene Nachrichten. Sie bleiben auf diesem Gerät, bis sie gesendet oder gelöscht sind.
class Drafts extends ChangeNotifier {
  Drafts(this._prefs) {
    final saved = _prefs.getString(_key);
    if (saved == null) return;
    try {
      for (final MapEntry(:key, :value) in (jsonDecode(saved) as Map<String, dynamic>).entries) {
        final v = value as Map;
        _all[key] = (text: v['text'] as String, replyRoom: v['room'] as String?, replyEvent: v['event'] as String?);
      }
    } catch (_) {
      // Unlesbares wird beim nächsten Entwurf überschrieben.
    }
  }
  static const _key = 'drafts';
  final SharedPreferences _prefs;
  final _all = <String, Draft>{};

  /// Bei zusammengefassten Chats zählt der Entwurf für alle.
  Draft? of(Iterable<Room> rooms) => rooms.map((r) => _all[r.id]).nonNulls.firstOrNull;

  /// Leerer Text entfernt den Entwurf.
  void save(List<Room> rooms, Draft draft) {
    final empty = draft.text.trim().isEmpty;
    if (empty ? of(rooms) == null : _all[rooms.first.id] == draft) return;
    for (final r in rooms) {
      _all.remove(r.id);
    }
    if (!empty) _all[rooms.first.id] = draft;
    _prefs.setString(_key, jsonEncode({
      for (final MapEntry(:key, :value) in _all.entries)
        key: {'text': value.text, 'room': ?value.replyRoom, 'event': ?value.replyEvent}
    })).ignore();
    // Gespeichert wird auch, während eine Seite abgebaut wird. Dann darf sich nichts neu aufbauen.
    scheduleMicrotask(notifyListeners);
  }

  Future<void> clear() async {
    _all.clear();
    await _prefs.remove(_key);
  }
}
