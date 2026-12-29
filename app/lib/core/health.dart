import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:matrix/matrix.dart' show Logs;
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import 'accounts.dart';
import 'device.dart';
import 'i18n.dart';
import 'networks.dart';

/// Merkt, wenn ein Konto nicht mehr verbunden ist, und sagt es einmal.
class Health extends ChangeNotifier {
  Health(this._api, this._prefs, {this._accounts, DateTime Function()? now}) : _now = now ?? DateTime.now {
    final saved = _prefs.getString(_key);
    if (saved == null) return;
    try {
      for (final MapEntry(:key, :value) in (jsonDecode(saved) as Map<String, dynamic>).entries) {
        // Frühere Versionen kannten nur das Netzwerk, nicht das Konto.
        if (!key.contains('/')) continue;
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
  final Accounts? _accounts;
  final DateTime Function() _now;

  /// Was gerade nicht verbunden ist, seit wann, und ob das schon gemeldet wurde.
  /// Der Schlüssel besteht aus Netzwerk und Konto. Zu blocked siehe [Account.blocked].
  final _open = <String, ({DateTime since, bool told, bool signedOut, String? blocked})>{};

  /// Aussetzer beheben die Bridges meist selbst. Erst danach lohnt sich ein Hinweis.
  static const patience = Duration(minutes: 30);
  DateTime? checked;
  bool _closed = false;

  bool _due(String id) =>
      switch (_open[id]) { final o? => o.signedOut || !_now().isBefore(o.since.add(patience)), null => false };

  /// Konten, über die gerade nichts ankommt, jeweils als Schlüssel aus Netzwerk und Konto.
  List<String> get down => [
        for (final n in networkStyles.keys)
          for (final key in _open.keys) if (key.startsWith('$n/') && _due(key)) key,
      ];

  /// Muss man sich dort neu anmelden, oder fehlt nur gerade die Verbindung?
  bool signedOut(String key) => _open[key]?.signedOut ?? false;

  String describe(String key) {
    final cut = key.indexOf('/');
    final n = networkStyles[key.substring(0, cut)]!, account = _accounts?.name(n.id, key.substring(cut + 1));
    final name = withAccount(n.name, account);
    return switch (_open[key]) {
      final o? when o.blocked != null => account == null ? n.todo(o.blocked!) : '$name: ${n.todo(o.blocked!)}',
      _ when signedOut(key) => tr('{0} is disconnected. New messages don\'t arrive until you connect it again.', [name]),
      _ => tr('{0} has had no connection for a while. New messages may be missing.', [name]),
    };
  }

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
    final renamed = _accounts?.set(id, accounts) ?? false;
    final before = (_encoded, down.join(' '));
    final bad = {for (final a in accounts) if (!a.ok || a.waiting) '$id/${a.id}': a};
    for (final key in [..._open.keys]) {
      if (!key.startsWith('$id/') || bad.containsKey(key)) continue;
      if (_open.remove(key)!.told) await Device.instance.cancelNetwork(key);
    }
    for (final MapEntry(:key, value: a) in bad.entries) {
      final old = _open[key];
      final now = (since: old?.since ?? _now(), told: old?.told ?? false, signedOut: a.signedOut, blocked: a.blocked);
      _open[key] = now;
      if (!notify || now.told || !_due(key)) continue;
      _open[key] = (since: now.since, told: true, signedOut: now.signedOut, blocked: now.blocked);
      await Device.instance.notifyNetwork(key, networkStyles[id]!.name, describe(key));
    }
    if (_closed) return;
    final changed = before != (_encoded, down.join(' '));
    if (changed) await _prefs.setString(_key, _encoded);
    if ((changed || renamed) && !_closed) notifyListeners();
  }

  String get _encoded => jsonEncode({
        for (final MapEntry(:key, :value) in _open.entries)
          key: {
            'since': value.since.millisecondsSinceEpoch,
            'told': value.told,
            'out': value.signedOut,
            'blocked': ?value.blocked
          }
      });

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
