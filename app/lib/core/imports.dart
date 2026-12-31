import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;

import 'package:intl/intl.dart';

import '../api.dart';
import 'i18n.dart';
import 'networks.dart';

/// Stand beim Laden alter Nachrichten eines Netzwerks.
class ImportProgress {
  ImportProgress.fromJson(Map<String, dynamic> j)
      : messages = j['messages'] as int? ?? 0,
        chats = j['chats'] as int? ?? 0,
        waiting = j['waiting'] as int?;
  final int messages, chats;

  /// Wie viele noch kommen. Das weiß nur WhatsApp, sonst null.
  final int? waiting;

  double? get fraction => waiting == null || messages + waiting! == 0 ? null : messages / (messages + waiting!);

  /// Etwa "38 %", ohne bekanntes Ende die Zahl der geladenen Nachrichten.
  String get short => switch (fraction) {
        // Erst wenn nichts mehr wartet, ist es wirklich fertig.
        final f? => '${(f * 100).floor()} %',
        _ => tr('{0} messages', [NumberFormat.decimalPattern(language).format(messages)]),
      };

  String get long {
    final f = NumberFormat.decimalPattern(language);
    return waiting == null
        ? tr('Loading older messages: {0} so far', [f.format(messages)])
        : tr('Loading older messages: {0} of about {1}', [f.format(messages), f.format(messages + waiting!)]);
  }
}

/// Eine Zeile für alle Netzwerke, die gerade laden.
String describeImports(Map<String, ImportProgress> active) => tr('Loading older messages: {0}', [
      [for (final MapEntry(:key, :value) in active.entries) '${networkStyles[key]?.name ?? key} ${value.short}'].join(', ')
    ]);

/// Fragt den Server, welche Netzwerke gerade alte Nachrichten laden.
class Imports extends ChangeNotifier with WidgetsBindingObserver {
  Imports(this._session, [http.Client? client]) : _http = client ?? http.Client() {
    WidgetsBinding.instance.addObserver(this);
    _next(Duration.zero);
  }
  final Session _session;
  final http.Client _http;
  Map<String, ImportProgress> active = const {};

  /// Messages of a network when the server first named it.
  final _start = <String, int>{};

  /// In a quiet network the server takes every new message for an import, because the ones before it are old.
  /// With WhatsApp it knows what is still waiting. Elsewhere only a count that really climbs is one.
  bool _real(String network, ImportProgress p) =>
      p.waiting != null || p.messages - (_start[network] ??= p.messages) >= 15;

  /// Hält der Server die Chats mehrerer Konten eines Netzwerks getrennt? Null, solange das nicht bekannt ist.
  bool? separate;
  Timer? _timer;
  bool _closed = false;

  void _next(Duration d) {
    _timer?.cancel();
    if (!_closed) _timer = Timer(d, _ask);
  }

  Future<void> _ask() async {
    var known = true, named = active.isNotEmpty;
    try {
      final r = await _http.get(_session.server.replace(path: '/_matrix/client/unstable/org.a11chats/import'),
          headers: {'Authorization': 'Bearer ${_session.token}'}).timeout(const Duration(seconds: 20));
      if (r.statusCode == 200) {
        final body = jsonDecode(r.body) as Map;
        separate = body['accounts'] == true;
        final all = (body['networks'] as Map).cast<String, dynamic>();
        named = all.isNotEmpty;
        _start.removeWhere((network, _) => !all.containsKey(network));
        final now = {for (final MapEntry(:key, :value) in all.entries) key: ImportProgress.fromJson((value as Map).cast())};
        active = {
          for (final MapEntry(:key, :value) in now.entries)
            if (_real(key, value)) key: value,
        };
        if (!_closed) notifyListeners();
      } else if (r.statusCode == 404) {
        // Ältere Server kennen die Abfrage nicht.
        known = separate = false;
      }
    } catch (_) {
      // Ohne Netz bleibt der letzte Stand stehen.
    }
    final front = switch (WidgetsBinding.instance.lifecycleState) { null || AppLifecycleState.resumed => true, _ => false };
    if (front) _next(!known ? const Duration(minutes: 30) : Duration(seconds: named ? 8 : 45));
  }

  /// Nach dem Verbinden gleich nachsehen, statt auf den nächsten Takt zu warten.
  void soon() => _next(const Duration(seconds: 2));

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => state == AppLifecycleState.resumed ? _next(Duration.zero) : null;

  @override
  void dispose() {
    _closed = true;
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
