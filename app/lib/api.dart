import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'core/contacts.dart';
import 'core/i18n.dart';

/// Fehler mit einer Meldung, die direkt angezeigt werden kann.
class ApiException implements Exception {
  ApiException(this.message, [this.status]);
  final String message;
  final int? status;
  @override
  String toString() => message;
}

/// Macht aus einer Eingabe wie "chat.example.org" eine vollständige Adresse.
/// Unverschlüsseltes HTTP ist nur für den eigenen Rechner erlaubt.
Uri parseServer(String input) {
  var text = input.trim();
  if (text.isEmpty) throw ApiException(tr('Please enter the server address.'));
  if (!text.contains('://')) text = 'https://$text';
  final uri = Uri.tryParse(text);
  if (uri == null || uri.host.isEmpty || !uri.host.contains(RegExp(r'^[a-zA-Z0-9.-]+$'))) {
    throw ApiException(tr('This server address is not valid.'));
  }
  final local = uri.host == 'localhost' || uri.host == '127.0.0.1';
  if (uri.scheme != 'https' && !(uri.scheme == 'http' && local)) {
    throw ApiException(tr('The server address must start with https://.'));
  }
  return Uri(scheme: uri.scheme, host: uri.host, port: uri.hasPort ? uri.port : null);
}

class Session {
  const Session(this.server, this.userId, this.token);
  final Uri server;
  final String userId;
  final String token;
}

class LoginField {
  LoginField(Map<String, dynamic> j)
      : id = j['id'] as String,
        type = j['type'] as String? ?? '',
        name = j['name'] as String? ?? j['id'] as String,
        description = j['description'] as String? ?? '',
        initial = j['default_value'] as String? ?? '',
        options = [...?(j['options'] as List?)?.cast<String>()];
  final String id, type, name, description, initial;
  final List<String> options;
  bool get secret => type == 'password' || type == 'token';
}

/// Ein Schritt beim Verbinden eines Netzwerks, wie ihn die Bridge vorgibt.
class LoginStep {
  LoginStep(Map<String, dynamic> j)
      : loginId = j['login_id'] as String? ?? '',
        stepId = j['step_id'] as String? ?? '',
        type = j['type'] as String? ?? '',
        instructions = j['instructions'] as String? ?? '',
        _params = (j[j['type']] as Map?)?.cast<String, dynamic>() ?? const {};
  final String loginId, stepId, type, instructions;
  final Map<String, dynamic> _params;

  bool get isComplete => type == 'complete';
  String get displayType => _params['type'] as String? ?? '';
  String get displayData => _params['data'] as String? ?? '';
  /// Vorgaben für die Anmeldung auf der Webseite des Netzwerks.
  Map<String, dynamic> get params => _params;

  /// Bilder zum Schritt, etwa mit Zeichen, die man abtippen soll.
  List<Uint8List> get images => [
        for (final a in (_params['attachments'] as List? ?? const []))
          if (a case {'content': final String data, 'info': {'mimetype': final String mime}} when mime.startsWith('image/'))
            base64Decode(data),
      ];
  List<LoginField> get fields =>
      [for (final f in (_params['fields'] as List? ?? const [])) LoginField((f as Map).cast())];
}

class Account {
  Account(Map<String, dynamic> j)
      : id = j['id'] as String,
        name = j['name'] as String? ?? '',
        state = (j['state'] as Map?)?['state_event'] as String? ?? '',
        error = (j['state'] as Map?)?['error'] as String? ?? '',
        message = (j['state'] as Map?)?['message'] as String? ?? '',
        _action = (j['state'] as Map?)?['user_action'] as String? ?? '';
  final String id, name, state, error, message, _action;

  /// Zum Unterscheiden mehrerer Konten, meist Nummer oder Benutzername.
  String get label => name.isEmpty ? id : name;

  /// Das Netzwerk hat die Anmeldung beendet, von allein kommt sie nicht zurück.
  bool get signedOut => const {'BAD_CREDENTIALS', 'LOGGED_OUT'}.contains(state);

  /// Das Netzwerk wartet auf etwas in seiner eigenen App, etwa die Zustimmung zu neuen Bedingungen.
  /// Die Anmeldung gilt weiter, danach geht es von allein weiter. Der Text sagt, was fehlt, und kann leer sein.
  String? get blocked => !ok && _action == 'OPEN_NATIVE' ? message : null;

  /// Ist es das nicht, hilft erneutes Anmelden, außer bei [blocked]. Aussetzer behebt die Bridge selbst.
  bool get ok => !const {'BAD_CREDENTIALS', 'LOGGED_OUT', 'UNKNOWN_ERROR'}.contains(state);

  /// Noch nicht bereit. Direkt nach der Anmeldung meldet die Bridge einige Sekunden lang gar keinen Stand.
  bool get waiting => ok && state != 'CONNECTED' && state != 'BACKFILLING';
  bool get phoneSilent => waiting && error.contains('phone-not-responding');
}

/// Ein Discord-Server, dessen Kanäle sich einzeln dazuholen lassen.
class Guild {
  Guild(Map<String, dynamic> j)
      : id = j['id'] as String,
        name = j['name'] as String? ?? '',
        on = j['bridged'] == true;
  final String id, name;
  final bool on;
}

/// Stand einer Umfrage, wie ihn das Netzwerk selbst zählt.
class PollCounts {
  PollCounts(Map<String, dynamic> j)
      : closed = j['closed'] == true,
        voters = j['total_voters'] as int? ?? 0,
        votes = {for (final a in _answers(j)) a['id'] as String: a['voters'] as int? ?? 0},
        mine = {for (final a in _answers(j)) if (a['chosen'] == true) a['id'] as String};
  final bool closed;
  final int voters;
  final Map<String, int> votes;
  final Set<String> mine;
  static Iterable<Map<Object?, Object?>> _answers(Map<String, dynamic> j) => (j['answers'] as List? ?? const []).whereType<Map>();
}

/// Alle Anfragen an ein Netzwerk nehmen mit login die Kennung eines Kontos, siehe [Account.id].
/// Ohne sie wählt die Bridge selbst eines aus.
class Api {
  Api(this.session, [http.Client? client]) : _http = client ?? http.Client();
  final Session session;
  final http.Client _http;

  Future<List<Account>> accounts(String network) async {
    final j = await _bridge('GET', network, ['whoami']);
    return [for (final l in (j['logins'] as List? ?? const [])) Account((l as Map).cast())];
  }

  Future<Set<String>> flows(String network) async {
    final j = await _bridge('GET', network, ['login', 'flows']);
    return {for (final f in (j['flows'] as List? ?? const [])) (f as Map)['id'] as String};
  }

  Future<LoginStep> start(String network, String flow) async =>
      LoginStep(await _bridge('POST', network, ['login', 'start', flow], body: const {}));

  /// Schickt Eingaben ab oder wartet, bis der angezeigte Code bestätigt ist.
  Future<LoginStep> submit(String network, LoginStep step, [Map<String, String> values = const {}]) async =>
      LoginStep(await _bridge('POST', network, ['login', 'step', step.loginId, step.stepId, step.type],
          body: values, timeout: const Duration(minutes: 5)));

  Future<void> cancel(String network, LoginStep step) =>
      _bridge('POST', network, ['login', 'cancel', step.loginId], body: const {});

  Future<void> disconnect(String network, Account account) =>
      _bridge('POST', network, ['logout', account.id], body: const {});

  Future<List<Contact>> contacts(String network, {String? login}) async {
    final j = await _bridge('GET', network, ['contacts'], login: login);
    return [for (final c in (j['contacts'] as List? ?? const [])) Contact.fromJson(network, (c as Map).cast())];
  }

  Future<Map<String, dynamic>> capabilities(String network) => _bridge('GET', network, ['capabilities']);

  Future<List<Contact>> searchUsers(String network, String query, {String? login}) async {
    final j = await _bridge('POST', network, ['search_users'], body: {'query': query}, login: login);
    return [for (final c in (j['results'] as List? ?? const [])) Contact.fromJson(network, (c as Map).cast())];
  }

  /// Öffnet einen Direktchat und liefert dessen Raum.
  Future<String> createDm(String network, String identifier, {String? login}) async {
    final j = await _bridge('POST', network, ['create_dm', identifier],
        body: const {}, timeout: const Duration(minutes: 1), login: login);
    final room = j['dm_room_mxid'] as String? ?? '';
    if (room.isEmpty) throw ApiException(tr('Nobody was found.'));
    return room;
  }

  /// Ohne [name], wo das Netzwerk beim Anlegen keinen annimmt.
  Future<String> createGroup(String network, String? name, List<String> people, {String? login}) async {
    final j = await _bridge('POST', network, ['create_group', 'group'],
        body: {'type': 'group', if (name != null) 'name': {'name': name}, 'participants': people},
        timeout: const Duration(minutes: 1),
        login: login);
    return j['mxid'] as String? ?? '';
  }

  Future<PollCounts> pollCounts(String network, String event, {String? login}) async =>
      PollCounts(await _bridge('GET', network, ['poll_results', event], login: login));

  // Die Auswahl der Server gibt es nur bei Discord, und nur unter der alten Version der Schnittstelle.
  Future<List<Guild>> guilds({String? login}) async {
    final j = await _bridge('GET', 'discord', ['guilds'], version: 'v1', login: login);
    return [for (final g in (j['guilds'] as List? ?? const [])) Guild((g as Map).cast())]
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  Future<void> setGuild(Guild g, bool on, {String? login}) => _bridge(on ? 'POST' : 'DELETE', 'discord', ['guilds', g.id],
      body: on ? const {} : null, timeout: const Duration(minutes: 1), version: 'v1', login: login);

  /// Firebase-Angaben des Servers, oder null, wenn er kein Push über Google anbietet.
  Future<Map<String, String>?> pushOffer() async {
    try {
      return (await _push('GET')).cast<String, String>();
    } on ApiException catch (e) {
      if (e.status == 404) return null;
      rethrow;
    }
  }

  /// Lässt den Server ein Testsignal an dieses Gerät schicken.
  Future<void> testPush(String device) => _push('POST', {'device': device});

  Future<Map<String, dynamic>> _push(String method, [Map<String, dynamic>? body]) =>
      _send(_http, method, session.server.replace(path: '/_synapse/client/a11chats/push'), token: session.token, body: body);

  /// Stand des Server-Updates, oder null, wenn der Server es nicht per App anbietet.
  /// Mit [check] sieht er vorher nach einer neuen Version.
  Future<Map<String, dynamic>?> serverUpdate({bool check = false}) async {
    try {
      return await _update('GET', check ? const {'check': 'true'} : null);
    } on ApiException catch (e) {
      // 403: Nur wem der Server gehört, darf ihn aktualisieren.
      if (e.status == 404 || e.status == 403) return null;
      rethrow;
    }
  }

  /// Bittet den Server, sich zu aktualisieren. Was er einspielt, entscheidet er selbst.
  Future<void> startServerUpdate() => _update('POST');

  /// Stand der Sicherung, oder null, wenn der Server ihn nicht meldet.
  Future<Map<String, dynamic>?> backup() async {
    try {
      return await _send(_http, 'GET', session.server.replace(path: '/_synapse/client/a11chats/backup'),
          token: session.token);
    } on ApiException catch (e) {
      if (e.status == 404 || e.status == 403) return null;
      rethrow;
    }
  }

  Future<Map<String, dynamic>> _update(String method, [Map<String, String>? query]) => _send(
      _http, method, session.server.replace(path: '/_synapse/client/a11chats/update', queryParameters: query),
      token: session.token);

  Future<Map<String, dynamic>> _bridge(String method, String network, List<String> path,
          {Map<String, dynamic>? body, Duration timeout = const Duration(seconds: 30), String version = 'v3', String? login}) =>
      _send(
          _http,
          method,
          session.server.replace(
              pathSegments: ['_a11', 'connect', network, version, ...path],
              queryParameters: {'user_id': session.userId, 'login_id': ?login}),
          token: session.token,
          body: body,
          timeout: timeout);

  static Future<Map<String, dynamic>> _send(http.Client client, String method, Uri uri,
      {String? token, Map<String, dynamic>? body, Duration timeout = const Duration(seconds: 30)}) async {
    final request = http.Request(method, uri);
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    final http.Response response;
    try {
      response = await http.Response.fromStream(await client.send(request).timeout(timeout));
    } catch (_) {
      throw ApiException(tr('The server can\'t be reached. Please check the address and your internet connection.'));
    }
    Map<String, dynamic> json = const {};
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) json = decoded;
    } catch (_) {
      if (response.statusCode < 300 && response.body.isNotEmpty) {
        throw ApiException(tr('There is no A11Chats server at this address.'));
      }
    }
    if (response.statusCode < 300) return json;
    throw ApiException(
        switch (json['errcode']) {
          'M_FORBIDDEN' => tr('Wrong username or password.'),
          'M_LIMIT_EXCEEDED' => tr('Too many attempts. Please wait a moment.'),
          'M_UNKNOWN_TOKEN' || 'M_MISSING_TOKEN' => tr('Your session has expired. Please sign in again.'),
          _ => json['error'] as String? ?? tr('The server reported an error ({0}).', [response.statusCode]),
        },
        response.statusCode);
  }
}
