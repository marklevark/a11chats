import 'dart:convert';

import 'package:http/http.dart' as http;

import '../api.dart';

/// Ruft im Browser fremde Seiten und Kartenbilder über den eigenen Server ab (config/synapse/a11_web.py).
/// Selbst darf der Browser fremde Seiten nicht lesen, und OpenStreetMap erführe von ihm die Adresse des Servers.
class ServerFetch extends http.BaseClient {
  ServerFetch([http.Client? client]) : _http = client ?? http.Client();
  final http.Client _http;

  /// Die laufende Anmeldung.
  static Session Function()? session;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final s = session?.call();
    if (s == null) throw StateError('Not signed in');
    final url = request.url, path = s.server.replace(path: '/_synapse/client/a11chats/web');
    final token = {'Authorization': 'Bearer ${s.token}'};
    if (url.host == 'tile.openstreetmap.org') {
      final [z, x, y] = url.path.split('.').first.split('/').skip(1).toList();
      // Ein GET, damit der Browser das Bild aufheben kann.
      return _http.send(
          http.Request('GET', path.replace(queryParameters: {'z': z, 'x': x, 'y': y}))..headers.addAll(token));
    }
    final r = await _http.send(http.Request('POST', path)
      ..headers.addAll({...token, 'Content-Type': 'application/json'})
      ..body = jsonEncode({'url': '$url', 'headers': request.headers}));
    // Fehlt der Stand der fremden Seite, hat der eigene Server abgelehnt.
    final status = int.tryParse(r.headers['x-a11-status'] ?? '');
    if (status == null) return http.StreamedResponse(r.stream, r.statusCode < 300 ? 502 : r.statusCode);
    final type = r.headers['x-a11-type'] ?? '', location = r.headers['x-a11-location'] ?? '';
    return http.StreamedResponse(r.stream, status, headers: {
      if (type.isNotEmpty) 'content-type': type,
      if (location.isNotEmpty) 'location': location,
    });
  }

  @override
  void close() => _http.close();
}
