import 'dart:math' as math;

import 'package:matrix/matrix.dart';

/// Breite und Länge in Grad.
typedef Point = ({double lat, double lon});

/// Ein Standort, den jemand geschickt hat.
class Place {
  const Place(this.point, {this.name = '', this.address = '', this.live = false});

  /// Fehlt, wenn das Netzwerk nur meldet, dass jemand seinen Live-Standort teilt.
  final Point? point;

  /// Beides leer, wenn nur die Koordinaten bekannt sind.
  final String name, address;

  /// Live geteilt. Die App kennt davon nur den Anfang, die Bewegung zeigt allein die Original-App.
  final bool live;

  static Place? of(Event e) {
    if (e.redacted || e.type != EventTypes.Message) return null;
    final text = e.text;
    if (e.messageType == MessageTypes.Notice) {
      // So meldet es die WhatsApp-Bridge, wenn die Position fehlt.
      final m = _started.firstMatch(text);
      return m == null ? null : Place(null, name: m[1]?.trim() ?? '', live: true);
    }
    if (e.messageType != MessageTypes.Location) return null;
    final point = parseGeo(e.content.tryGet<String>('geo_uri') ?? '');
    if (point == null) return null;
    final about = e.content.tryGetMap<String, Object?>('org.matrix.msc3488.location')?['description'];
    final title = about is String && !_kind.hasMatch(about) ? about.trim() : '';
    final lines = [
      for (final line in text.split('\n'))
        if (_clean(line, title) case final s when s.isNotEmpty) s,
    ];
    if (title.isNotEmpty) lines.insert(0, title);
    return Place(point,
        name: lines.firstOrNull ?? '', address: lines.skip(1).join('\n'), live: _live.hasMatch(text));
  }

  /// Die Bridges schreiben Art, Name, Koordinaten, Link und einen Hinweis in den Text. Übrig bleiben soll nur,
  /// was jemand über den Ort wissen will.
  static String _clean(String line, String title) {
    var s = line.trim();
    if (title.isNotEmpty && s.startsWith('$title:')) s = s.substring(title.length + 1);
    s = s.replaceFirst(_kind, '').replaceAll(_degrees, '').trim();
    return s == title || _noise.hasMatch(s) ? '' : s;
  }

  static final _started = RegExp(r'^Started sharing live location(?:: ([^\n]*))?\n\nUse the WhatsApp app');
  static final _live = RegExp(r'^live location\b', caseSensitive: false);
  static final _kind = RegExp(r'^(?:live )?location(?: \(see your [^)]*\)| sharing started)?(?::\s*|$)', caseSensitive: false);
  static final _degrees = RegExp(r'\(?\d+(?:\.\d+)?° ?[NS],? \d+(?:\.\d+)?° ?[EW]\)?');
  static final _noise =
      RegExp(r'^(?:https?://\S+|Location was shared at .*|Live updates are only visible .*|You can see the location in .*)$');
}

/// Liest „geo:52.5,13.4;u=10“. Messenger schickt stattdessen manchmal einen Link mit lat und long.
Point? parseGeo(String uri) {
  final m = RegExp(r'^geo:(-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)(?:[,;?].*)?$').firstMatch(uri) ??
      RegExp(r'^geo:.*[?&]lat=(-?\d+(?:\.\d+)?)&long=(-?\d+(?:\.\d+)?)(?:&.*)?$').firstMatch(uri);
  if (m == null) return null;
  final lat = double.parse(m[1]!), lon = double.parse(m[2]!);
  return lat.abs() > 90 || lon.abs() > 180 ? null : (lat: lat, lon: lon);
}

/// Sechs Stellen sind etwa zehn Zentimeter. Die Bridges verstehen nur „geo:Breite,Länge“ ohne Zusätze.
String _digits(Point p) => '${p.lat.toStringAsFixed(6)},${p.lon.toStringAsFixed(6)}';

/// Inhalt der Nachricht. [label] sehen nur Programme, die keine Karte zeigen.
Map<String, Object?> placeContent(Point p, String label) =>
    {'msgtype': MessageTypes.Location, 'body': label, 'geo_uri': 'geo:${_digits(p)}'};

/// Für die Karten-App auf dem Handy. Der Name steht dort an der Nadel.
Uri mapsUri(Point p, String name) {
  // Klammern würden den Namen beenden.
  final label = name.replaceAll(RegExp(r'[()]'), ' ').trim();
  return Uri.parse('geo:${_digits(p)}?q=${_digits(p)}${label.isEmpty ? '' : '(${Uri.encodeComponent(label)})'}');
}

/// Dieselbe Stelle im Browser.
Uri osmUri(Point p) => Uri.parse('https://www.openstreetmap.org/?mlat=${p.lat.toStringAsFixed(6)}'
    '&mlon=${p.lon.toStringAsFixed(6)}#map=16/${p.lat.toStringAsFixed(5)}/${p.lon.toStringAsFixed(5)}');

/// Ein Kartenbild und seine linke obere Ecke, gemessen vom Punkt in der Mitte.
typedef Tile = ({int x, int y, double left, double top});

/// Die Kartenbilder, die ein Rechteck um [p] füllen. Jedes ist [size] breit und hoch.
List<Tile> tilesAround(Point p, {required int zoom, required double size, required double width, required double height}) {
  final n = 1 << zoom;
  // Näher an den Polen endet die Karte.
  final lat = p.lat.clamp(-85.05, 85.05) * math.pi / 180;
  final x = (p.lon + 180) / 360 * n;
  final y = (1 - math.log(math.tan(lat) + 1 / math.cos(lat)) / math.pi) / 2 * n;
  final w = width / 2 / size, h = height / 2 / size;
  return [
    for (var ty = (y - h).floor(); ty < y + h; ty++)
      if (ty >= 0 && ty < n)
        for (var tx = (x - w).floor(); tx < x + w; tx++) (x: tx % n, y: ty, left: (tx - x) * size, top: (ty - y) * size),
  ];
}
