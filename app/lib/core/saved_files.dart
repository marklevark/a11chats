import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'device.dart';

/// Wo die Dateien aus Chats auf diesem Gerät liegen, gespeicherte und selbst verschickte. Im Browser bleibt das leer,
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

  /// Die Datei wurde gespeichert.
  void add(String event, String uri) {
    // Wer eine andere Datei überschreibt, hat die alte nicht mehr.
    _all.removeWhere((_, v) => v == uri);
    link(event, uri);
  }

  /// Die Datei liegt schon auf dem Gerät und wird verschickt, vielleicht auch mehrmals.
  void link(String event, String uri) {
    _all.remove(event);
    _all[event] = uri;
    while (_all.length > _most) {
      _all.remove(_all.keys.first);
    }
    _changed();
  }

  /// Beim Senden bekommt die Nachricht vom Server ihre endgültige Kennung.
  void sent(String txid, String event) {
    if (_all.remove(txid) case final uri?) link(event, uri);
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
