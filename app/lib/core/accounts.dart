import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import 'contacts.dart';

/// Etwa „WhatsApp (+49 …)“, ohne Konto nur das Netzwerk.
String withAccount(String network, String? account) => account == null ? network : '$network ($account)';

/// Kurz genug für die Chatliste: Von einer Nummer reichen die letzten Ziffern.
String shortAccount(String name) {
  final phone = normalPhone(name);
  return phone == null ? name : '…${phone.substring(phone.length - 4)}';
}

/// Merkt sich, wie die eigenen Konten heißen. Die Chats selbst nennen nur deren Kennung.
class Accounts {
  Accounts(this._prefs) {
    try {
      final saved = jsonDecode(_prefs.getString(_key) ?? '{}') as Map<String, dynamic>;
      for (final MapEntry(:key, :value) in saved.entries) {
        _names[key] = (value as Map).cast<String, String>();
      }
    } catch (_) {
      // Die Bridges nennen sie bald wieder.
    }
  }
  static const _key = 'accounts';

  /// Die Konten einer Anmeldung.
  static final of = Expando<Accounts>();
  final SharedPreferences _prefs;
  final _names = <String, Map<String, String>>{};

  /// Name eines Kontos, aber nur, wenn es dort mehrere gibt. Sonst sagt er nichts Neues.
  String? name(String network, String id) => switch (_names[network]) { final n? when n.length > 1 => n[id], _ => null };

  /// Nimmt die Konten eines Netzwerks auf und sagt, ob sich etwas geändert hat.
  bool set(String network, List<Account> accounts) {
    final names = {for (final a in accounts) a.id: a.label};
    if (mapEquals(names, _names[network] ?? const {})) return false;
    names.isEmpty ? _names.remove(network) : _names[network] = names;
    _prefs.setString(_key, jsonEncode(_names)).ignore();
    return true;
  }

  /// Beim Abmelden.
  Future<void> clear() async {
    _names.clear();
    await _prefs.remove(_key);
  }
}
