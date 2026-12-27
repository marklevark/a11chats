import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:matrix/matrix.dart' show Logs;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import 'device.dart';
import 'i18n.dart';

/// Repo auf GitHub, aus dem neue Versionen kommen.
const repo = 'tp-97/a11chats';

/// Für eigene Ableger und Tests beim Bauen änderbar.
const _source = String.fromEnvironment('UPDATE_URL', defaultValue: 'https://api.github.com/repos/$repo/releases/latest');

/// Ist [a] neuer als [b]? Verglichen wird Zahl für Zahl, 0.10.0 ist also neuer als 0.9.1.
bool isNewer(String a, String b) {
  List<int> parts(String v) =>
      [for (final p in v.replaceFirst(RegExp('^v'), '').split(RegExp('[+-]')).first.split('.')) int.tryParse(p) ?? 0];
  final x = parts(a), y = parts(b);
  for (var i = 0; i < x.length || i < y.length; i++) {
    final d = (i < x.length ? x[i] : 0) - (i < y.length ? y[i] : 0);
    if (d != 0) return d > 0;
  }
  return false;
}

/// Eine veröffentlichte Version mit der Datei für dieses Gerät.
class Release {
  const Release(this.version, this.notes, this.url, this.size, this.sha256);
  final String version, notes;
  final Uri url;
  final int size;
  final String? sha256;

  /// Liefert null, wenn für [abis] keine Datei dabei ist.
  static Release? fromJson(Map<String, dynamic> j, List<String> abis) {
    final files = (j['assets'] as List? ?? const []).cast<Map<String, dynamic>>();
    for (final abi in abis) {
      for (final f in files) {
        if (!(f['name'] as String).endsWith('-$abi.apk')) continue;
        final digest = f['digest'] as String?;
        return Release(
            (j['tag_name'] as String).replaceFirst(RegExp('^v'), ''),
            (j['body'] as String? ?? '').trim(),
            Uri.parse(f['browser_download_url'] as String),
            f['size'] as int,
            digest != null && digest.startsWith('sha256:') ? digest.substring(7) : null);
      }
    }
    return null;
  }
}

enum UpdatePhase { idle, checking, downloading, installing }

/// Sucht auf GitHub nach neuen Versionen, lädt und installiert sie. Nur Android,
/// die Web-Version kommt immer vom eigenen Server.
class Updates extends ChangeNotifier with WidgetsBindingObserver {
  Updates([http.Client? client]) : _http = client ?? http.Client();
  static final instance = Updates();
  static const _every = Duration(hours: 12);
  static const _checkedKey = 'updateChecked', _autoKey = 'updateAuto', _hiddenKey = 'updateHidden';

  final http.Client _http;
  SharedPreferences? _prefs;
  List<String> _abis = const [];
  bool _started = false;

  String? installed;
  Release? available;
  UpdatePhase phase = UpdatePhase.idle;

  /// Anteil beim Laden, 0 bis 1.
  double progress = 0;
  String? problem;

  bool get automatic => _prefs?.getBool(_autoKey) ?? true;
  bool get hidden => available == null || _prefs?.getString(_hiddenKey) == available!.version;
  DateTime? get checked => switch (_prefs?.getInt(_checkedKey)) {
        final ms? => DateTime.fromMillisecondsSinceEpoch(ms),
        _ => null,
      };

  Future<void> start() async {
    if (_started || !Device.android) return;
    _started = true;
    _prefs = await SharedPreferences.getInstance();
    final info = await Device.instance.appInfo();
    if (info == null) return;
    installed = info.$1;
    _abis = info.$2;
    Device.instance.onUpdate = _installerSaid;
    WidgetsBinding.instance.addObserver(this);
    notifyListeners();
    // Nach dem Start immer nachsehen, sonst wäre eine schon gefundene Version vergessen.
    if (automatic) await check(quiet: true);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !automatic) return;
    final last = checked;
    if (last == null || DateTime.now().difference(last) > _every) check(quiet: true);
  }

  Future<void> setAutomatic(bool on) async {
    await _prefs?.setBool(_autoKey, on);
    notifyListeners();
  }

  /// Blendet den Hinweis über der Chatliste aus, bis es eine noch neuere Version gibt.
  Future<void> hide() async {
    if (available case final r?) await _prefs?.setString(_hiddenKey, r.version);
    notifyListeners();
  }

  /// [quiet] zeigt keine Fehler an, etwa wenn gerade kein Netz da ist.
  Future<void> check({bool quiet = false}) async {
    if (phase != UpdatePhase.idle || installed == null) return;
    _set(UpdatePhase.checking);
    String? error;
    try {
      final r = await _http
          .get(Uri.parse(_source), headers: {'Accept': 'application/vnd.github+json'}).timeout(const Duration(seconds: 20));
      // 404: Es gibt noch keine Veröffentlichung.
      if (r.statusCode != 200 && r.statusCode != 404) throw ApiException('HTTP ${r.statusCode}', r.statusCode);
      final found = r.statusCode == 404 ? null : Release.fromJson((jsonDecode(utf8.decode(r.bodyBytes)) as Map).cast(), _abis);
      available = found != null && isNewer(found.version, installed!) ? found : null;
      await _prefs?.setInt(_checkedKey, DateTime.now().millisecondsSinceEpoch);
      if (available == null) await _clean();
    } catch (e) {
      Logs().w('Update check failed', e);
      if (!quiet) error = tr('Couldn\'t check for updates. Please try again later.');
    }
    _set(UpdatePhase.idle, error);
  }

  Future<Directory> get _dir async => Directory('${(await getTemporaryDirectory()).path}/updates');

  Future<void> _clean() async {
    final d = await _dir;
    if (await d.exists()) await d.delete(recursive: true);
  }

  /// Lädt die neue Version und übergibt sie an Android. Danach beendet Android die App.
  Future<void> install() async {
    final r = available;
    if (r == null || phase != UpdatePhase.idle) return;
    progress = 0;
    _set(UpdatePhase.downloading);
    try {
      final file = File('${(await _dir).path}/${r.version}.apk');
      // Wer die Installation erst noch erlauben musste, lädt nicht noch einmal.
      if (!await file.exists() || await file.length() != r.size) {
        await _clean();
        await file.parent.create(recursive: true);
        await _download(r, file);
      }
      _set(UpdatePhase.installing);
      if (!await Device.instance.installUpdate(file.path, r.sha256)) {
        await _clean();
        _set(UpdatePhase.idle, tr('The download was damaged. Please try again.'));
      }
    } catch (e, s) {
      Logs().e('Update failed', e, s);
      _set(
          UpdatePhase.idle,
          phase == UpdatePhase.downloading
              ? tr('The download didn\'t work. Please check your connection and try again.')
              : tr('The update couldn\'t be installed. Please try again.'));
    }
  }

  Future<void> _download(Release r, File file) async {
    final reply = await _http.send(http.Request('GET', r.url)).timeout(const Duration(seconds: 30));
    if (reply.statusCode != 200) throw ApiException('HTTP ${reply.statusCode}', reply.statusCode);
    final out = file.openWrite();
    var got = 0;
    try {
      await for (final part in reply.stream.timeout(const Duration(seconds: 30))) {
        out.add(part);
        // Ohne Warten läge bei schnellem Netz die ganze Datei im Speicher.
        await out.flush();
        got += part.length;
        final p = r.size == 0 ? 0.0 : (got / r.size).clamp(0.0, 1.0);
        if ((p * 100).floor() != (progress * 100).floor()) {
          progress = p;
          notifyListeners();
        }
      }
    } finally {
      await out.close();
    }
    if (got != r.size) throw const FormatException('Incomplete download');
  }

  void _installerSaid(String state) => _set(
      UpdatePhase.idle,
      switch (state) {
        // Android fragt gerade nach, oder es wurde dort abgebrochen.
        'confirm' || 'aborted' => null,
        'conflict' => tr('This update doesn\'t fit the installed app. If you built A11Chats yourself, build the new version too.'),
        'storage' => tr('There isn\'t enough free space on the device.'),
        _ => tr('The update couldn\'t be installed. Please try again.'),
      });

  void _set(UpdatePhase p, [String? error]) {
    phase = p;
    problem = error;
    notifyListeners();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
