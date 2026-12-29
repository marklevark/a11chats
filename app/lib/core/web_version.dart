import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:matrix/matrix.dart' show Logs;

/// Version der Web-App. Sie kommt vom eigenen Server und ist nach dem Neuladen von selbst aktuell.
/// Ein offener Tab merkt das aber nicht, deshalb wird hier nachgesehen.
class WebVersion extends ChangeNotifier with WidgetsBindingObserver {
  WebVersion([http.Client? client]) : _http = client ?? http.Client();
  static final instance = WebVersion();
  static const _every = Duration(minutes: 15);

  final http.Client _http;
  Timer? _clock;
  DateTime? _checked;

  /// Version in diesem Tab und die auf dem Server.
  String? running, _latest;

  /// Liegt auf dem Server etwas anderes, hier die Version davon.
  String? get available => _latest == running ? null : _latest;

  Future<void> start() async {
    if (_clock != null) return;
    _clock = Timer.periodic(_every, (_) => check());
    WidgetsBinding.instance.addObserver(this);
    await check();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final last = _checked;
    if (state == AppLifecycleState.resumed && (last == null || DateTime.now().difference(last) > _every)) check();
  }

  /// Sagt, ob der Server geantwortet hat.
  Future<bool> check() async {
    _checked = DateTime.now();
    try {
      final r = await _http.get(Uri.base.resolve('version.json')).timeout(const Duration(seconds: 20));
      final version = (jsonDecode(utf8.decode(r.bodyBytes)) as Map)['version'];
      if (r.statusCode != 200 || version is! String) return false;
      // Die erste Antwort kommt gleich nach dem Laden, also läuft genau diese Version.
      running ??= version;
      _latest = version;
      notifyListeners();
      return true;
    } catch (e) {
      // Der Server ist gerade nicht erreichbar, etwa während eines Updates.
      Logs().i('Version unknown: ${e.runtimeType}');
      return false;
    }
  }

  @override
  void dispose() {
    _clock?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
