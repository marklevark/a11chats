import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:matrix/matrix.dart' show Logs;

import '../api.dart';
import 'i18n.dart';
import 'updates.dart' show isNewer;

/// Aktualisiert den eigenen Server. Die App stößt das nur an und zeigt den Stand,
/// die Arbeit macht scripts/update.sh auf dem Server.
class ServerUpdate extends ChangeNotifier {
  ServerUpdate(this._api);
  final Api _api;

  static const _running = {'waiting', 'checking', 'downloading', 'backup', 'installing'};

  /// Bietet der Server das an? Null, solange es nicht bekannt ist.
  bool? offered;
  String? installed;
  String? _latest;
  String notes = '';
  String _phase = '', _error = '';

  /// Der Server antwortet gerade nicht. Beim Einspielen ist das normal.
  bool away = false;
  bool checking = false;
  String? _problem;
  Timer? _timer;
  bool _closed = false;

  bool get running => _running.contains(_phase);
  bool get finished => _phase == 'done';

  /// Neue Version, sonst null.
  String? get available => switch ((_latest, installed)) {
        (final l?, final i?) when isNewer(l, i) => l,
        _ => null,
      };

  /// Was gerade passiert.
  String get step => switch (_phase) {
        'waiting' => tr('Waiting for the server. This can take a minute.'),
        'checking' => tr('Checking the new version …'),
        'downloading' => tr('Downloading …'),
        'backup' => tr('Making a backup …'),
        _ => away ? tr('The server is restarting …') : tr('Installing …'),
      };

  String? get problem => _problem ?? switch (_phase) {
        'stalled' => tr('The server isn\'t reacting. Please check on the server whether cron is running.'),
        'failed' => switch (_error) {
            'offline' => tr('The server couldn\'t download the update. Please try again later.'),
            'signature' => tr('The update isn\'t signed correctly and was not installed.'),
            'nobackup' => tr('There is no backup yet. Please set it up on the server first: scripts/backup.sh install'),
            'backup' => tr('The backup didn\'t work, so nothing was changed. Details are in update.log on the server.'),
            'space' => tr('There isn\'t enough free space on the server.'),
            'manual' => tr('This update has to be done on the server because the database gets a new major version.'),
            'interrupted' => tr('The update was interrupted. The previous version is running again.'),
            'broken' => tr('The update failed and the previous version couldn\'t be restored. Your data from before the update is saved. Details are in update.log on the server.'),
            _ => tr('The update didn\'t work. The previous version is running again.'),
          },
        _ => null,
      };

  /// Liest den Stand. Mit [check] sieht der Server auch nach einer neuen Version,
  /// [quiet] zeigt dabei keine Fehler an.
  Future<void> load({bool check = false, bool quiet = false}) async {
    if (checking) return;
    checking = check;
    if (!quiet) _problem = null;
    _tell();
    try {
      final j = await _api.serverUpdate(check: check);
      away = false;
      offered = j != null;
      if (j != null) {
        _read(j);
        if (j['check_failed'] == true && !quiet) {
          _problem = tr('Couldn\'t check for updates. Please try again later.');
        }
      }
    } on ApiException catch (e) {
      Logs().w('Server update state not available', e);
      away = true;
      if (!quiet && !running) _problem = e.message;
    }
    checking = false;
    _watch();
    _tell();
  }

  void _read(Map<String, dynamic> j) {
    installed = j['installed'] as String?;
    if (j['latest'] case final Map<dynamic, dynamic> l) {
      _latest = l['version'] as String?;
      notes = l['notes'] as String? ?? '';
    }
    final job = j['job'] as Map?;
    _phase = job?['phase'] as String? ?? '';
    _error = job?['error'] as String? ?? '';
  }

  Future<void> start() async {
    if (running) return;
    _problem = null;
    _phase = 'waiting';
    _tell();
    try {
      await _api.startServerUpdate();
    } on ApiException catch (e) {
      // 409: Es läuft schon eins, etwa von einem anderen Gerät angestoßen.
      if (e.status != 409) {
        _phase = '';
        _problem = e.message;
      }
    }
    _watch();
    _tell();
  }

  /// Fragt nach, solange etwas läuft. Während des Neustarts antwortet der Server nicht.
  void _watch() {
    _timer?.cancel();
    if (!running || _closed) return;
    _timer = Timer(const Duration(seconds: 3), () => load(quiet: true));
  }

  void _tell() {
    if (!_closed) notifyListeners();
  }

  @override
  void dispose() {
    _closed = true;
    _timer?.cancel();
    super.dispose();
  }
}
