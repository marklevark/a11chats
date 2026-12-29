import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:matrix/matrix.dart' show Logs;
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import 'device.dart';
import 'i18n.dart';
import 'networks.dart';

/// Merkt, wenn ein Netzwerk nicht mehr verbunden ist, und sagt es einmal.
class Health extends ChangeNotifier {
  Health(this._api, this._prefs, {DateTime Function()? now}) : _now = now ?? DateTime.now {
    final saved = _prefs.getString(_key);
    if (saved == null) return;
    try {
      for (final MapEntry(:key, :value) in (jsonDecode(saved) as Map<String, dynamic>).entries) {
        final v = value as Map;
        _open[key] = (
          since: DateTime.fromMillisecondsSinceEpoch(v['since'] as int),
          told: v['told'] as bool,
          signedOut: v['out'] as bool,
          blocked: v['blocked'] as String?
        );
      }
    } catch (_) {
      // Dann beginnt die Beobachtung neu.
    }
  }
  static const _key = 'networksDown';
  final Api _api;
  final SharedPreferences _prefs;
  final DateTime Function() _now;

  /// Was gerade nicht verbunden ist, seit wann, und ob das schon gemeldet wurde.
  /// Zu blocked siehe [Account.blocked].
  final _open = <String, ({DateTime since, bool told, bool signedOut, String? blocked})>{};

  /// Aussetzer beheben die Bridges meist selbst. Erst danach lohnt sich ein Hinweis.
  static const patience = Duration(minutes: 30);
  DateTime? checked;
  bool _closed = false;

  bool _due(String id) =>
      switch (_open[id]) { final o? => o.signedOut || !_now().isBefore(o.since.add(patience)), null => false };

  /// Netzwerke, über die gerade nichts ankommt.
  List<NetworkStyle> get down => [for (final n in networkStyles.values) if (_due(n.id)) n];

  /// Muss man sich dort neu anmelden, oder fehlt nur gerade die Verbindung?
  bool signedOut(NetworkStyle n) => _open[n.id]?.signedOut ?? false;

  String describe(NetworkStyle n) => switch (_open[n.id]) {
        final o? when o.blocked != null => n.todo(o.blocked!),
        _ when signedOut(n) =>
          tr('{0} is disconnected. New messages don\'t arrive until you connect it again.', [n.name]),
        _ => tr('{0} has had no connection for a while. New messages may be missing.', [n.name]),
      };

  /// Fragt alle Bridges. Ist der Server nicht erreichbar, bleibt der letzte Stand.
  Future<void> check({bool notify = false}) async {
    checked = _now();
    await Future.wait(networkStyles.keys.map((id) async {
      try {
        await report(id, await _api.accounts(id), notify: notify);
      } on ApiException catch (e) {
        Logs().w('State of $id not available', e);
      }
    }));
  }

  /// Nimmt den Stand eines Netzwerks auf. [notify] meldet ihn auch über Android oder den Browser.
  Future<void> report(String id, List<Account> accounts, {bool notify = false}) async {
    if (_closed) return;
    final before = (_open[id], _due(id));
    final bad = [for (final a in accounts) if (!a.ok || a.waiting) a];
    if (bad.isEmpty) {
      final old = _open.remove(id);
      if (old == null) return;
      if (old.told) await Device.instance.cancelNetwork(id);
    } else {
      final old = _open[id];
      _open[id] = (
        since: old?.since ?? _now(),
        told: old?.told ?? false,
        signedOut: bad.any((a) => a.signedOut),
        blocked: bad.map((a) => a.blocked).nonNulls.firstOrNull
      );
      if (notify && _due(id) && !_open[id]!.told) {
        final n = networkStyles[id]!;
        _open[id] = (since: _open[id]!.since, told: true, signedOut: _open[id]!.signedOut, blocked: _open[id]!.blocked);
        await Device.instance.notifyNetwork(id, n.name, describe(n));
      }
    }
    if (before == (_open[id], _due(id)) || _closed) return;
    await _prefs.setString(
        _key,
        jsonEncode({
          for (final MapEntry(:key, :value) in _open.entries)
            key: {
              'since': value.since.millisecondsSinceEpoch,
              'told': value.told,
              'out': value.signedOut,
              'blocked': ?value.blocked
            }
        }));
    if (!_closed) notifyListeners();
  }

  /// Beim Abmelden.
  Future<void> clear() async {
    dispose();
    await _prefs.remove(_key);
  }

  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }
}
