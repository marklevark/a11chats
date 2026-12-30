import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'device.dart';

/// Wo die Dateien aus Chats auf diesem Gerät gespeichert sind. Im Browser bleibt das leer,
/// er verrät nicht, was aus einem Download geworden ist.
class SavedFiles extends ChangeNotifier {
  SavedFiles(this._prefs) {
    try {
      _all.addAll((jsonDecode(_prefs.getString(_key) ?? '{}') as Map<String, dynamic>).cast<String, String>());
    } catch (_) {
      // Unlesbares wird beim nächsten Speichern überschrieben.
    }
  }
  static final of = Expando<SavedFiles>();
  static const _key = 'savedFiles';

  /// Mehr Freigaben hebt auch die Android-Seite nicht auf.
  static const _most = 100;
  final SharedPreferences _prefs;

  /// Adresse je Nachricht, die neueste hinten.
  final _all = <String, String>{};

  bool has(String event) => _all.containsKey(event);

  void add(String event, String uri) {
    // Wer eine andere Datei überschreibt, hat die alte nicht mehr.
    _all.removeWhere((k, v) => k == event || v == uri);
    _all[event] = uri;
    while (_all.length > _most) {
      _all.remove(_all.keys.first);
    }
    _changed();
  }

  /// Vergisst die Datei, wenn sie inzwischen gelöscht wurde.
  Future<void> check(String event) async {
    final uri = _all[event];
    if (uri != null && !await Device.instance.fileExists(uri)) _forget(event, uri);
  }

  /// Öffnet die Datei, falls es sie noch gibt.
  Future<FileOpening> open(String event, String mime) async {
    final uri = _all[event];
    if (uri == null) return FileOpening.gone;
    final result = await Device.instance.openFile(uri, mime);
    if (result == FileOpening.gone) _forget(event, uri);
    return result;
  }

  void _forget(String event, String uri) {
    // Vielleicht wurde sie gerade neu gespeichert.
    if (_all[event] != uri) return;
    _all.remove(event);
    _changed();
  }

  void _changed() {
    _prefs.setString(_key, jsonEncode(_all)).ignore();
    notifyListeners();
  }

  Future<void> clear() async {
    _all.clear();
    await _prefs.remove(_key);
    notifyListeners();
  }
}
