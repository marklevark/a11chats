import 'package:flutter/foundation.dart';
import 'package:matrix/matrix.dart' show Logs;

import '../api.dart';
import 'format.dart';
import 'i18n.dart';

/// Wann der Server zuletzt gesichert wurde. Gesichert wird dort jede Nacht.
class BackupState extends ChangeNotifier {
  BackupState(this._api, {DateTime Function()? now}) : _now = now ?? DateTime.now;
  final Api _api;
  final DateTime Function() _now;

  /// Meldet der Server seinen Stand? Null, solange es nicht bekannt ist.
  bool? offered;

  /// Ist die Sicherung eingerichtet?
  bool on = false;

  /// Letzte geglückte Sicherung und letzter Versuch.
  DateTime? last, tried;
  bool _ok = true, _closed = false;
  DateTime? _loaded;

  /// Eine ausgefallene Nacht ist noch kein Grund zur Sorge.
  static const limit = Duration(hours: 50);

  bool get failed => on && !_ok;
  bool get late => switch (last ?? tried) { final t? => on && _now().difference(t) > limit, null => false };

  /// Es fehlt eine aktuelle Sicherung, obwohl sie eingerichtet ist.
  bool get problem => failed || late;

  String get summary {
    if (!on) return tr('Not set up yet');
    final at = last;
    final when = at == null ? tr('No backup yet') : tr('Last backup: {0}', ['${dayLabel(at, _now())}, ${clock(at)}']);
    return failed ? tr('The last attempt failed. {0}', [when]) : when;
  }

  String get advice {
    if (!on) return tr('Without a backup, everything is lost if the disk fails. Set it up on the server: scripts/backup.sh install');
    if (failed) return tr('Details are in backup.log in the data folder on the server. Check whether the backup drive is connected and has free space.');
    if (late) return tr('The server should make a backup every night. Check whether it was turned on and whether cron is running.');
    return tr('The server makes an encrypted backup every night. It can be opened with the recovery code.');
  }

  /// Fragt höchstens einmal in der Stunde nach.
  Future<void> load({bool force = false}) async {
    if (!force && _loaded != null && _now().difference(_loaded!) < const Duration(hours: 1)) return;
    try {
      final j = await _api.backup();
      _loaded = _now();
      offered = j != null;
      if (j != null) {
        DateTime? at(Object? s) => s is int && s > 0 ? DateTime.fromMillisecondsSinceEpoch(s * 1000) : null;
        on = j['on'] == true;
        last = at(j['last']);
        tried = at(j['tried']);
        _ok = j['ok'] != false;
      }
      if (!_closed) notifyListeners();
    } on ApiException catch (e) {
      Logs().w('Backup state not available', e);
    }
  }

  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }
}
