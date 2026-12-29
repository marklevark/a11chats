import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:http/http.dart' as http;
import 'package:matrix/matrix.dart' hide Device;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../core/device.dart';
import '../core/i18n.dart';
import '../core/networks.dart';
import '../core/place.dart';
import '../core/updates.dart' show repo;
import '../parts.dart';

/// Kartenbilder von OpenStreetMap. Nur für Orte, die gerade zu sehen sind.
class MapTiles {
  /// Im Test ohne Internet.
  @visibleForTesting
  static http.Client client = http.Client();

  /// OpenStreetMap verlangt vom Browser die Adresse der Seite, also des eigenen Servers.
  /// Die soll niemand erfahren, deshalb bleibt die Karte dort weg.
  static bool get allowed => !kIsWeb;

  /// So möchte OpenStreetMap Apps erkennen. Über den Nutzer steht nichts darin.
  static const _agent = {'User-Agent': 'A11Chats (+https://github.com/$repo)'};

  static final _recent = <String, Future<Uint8List?>>{};

  @visibleForTesting
  static void clear() => _recent.clear();

  static Future<Uint8List?> load(Client matrix, int zoom, int x, int y) {
    final path = '$zoom/$x/$y.png';
    final known = _recent.remove(path);
    if (known != null) return _recent[path] = known;
    if (_recent.length >= 60) _recent.remove(_recent.keys.first)?.ignore();
    final tile = _recent[path] = _load(matrix.database, Uri.https('tile.openstreetmap.org', '/$path'));
    // Ohne Verbindung soll es beim nächsten Mal wieder klappen können.
    tile.then((b) => b == null && identical(_recent[path], tile) ? _recent.remove(path)?.ignore() : null).ignore();
    return tile;
  }

  /// Bleibt im Zwischenspeicher der App, bis das SDK alte Dateien dort wegräumt.
  static Future<Uint8List?> _load(DatabaseApi store, Uri url) async {
    try {
      if (await store.getFile(url) case final Uint8List b when b.isNotEmpty) return b;
    } catch (_) {
      // Dann eben neu laden.
    }
    try {
      final r = await client.get(url, headers: _agent).timeout(const Duration(seconds: 20));
      // Eine Absage kommt als Bild mit diesem Vermerk.
      if (r.statusCode != 200 || r.headers.containsKey('x-blocked')) return null;
      await Future.sync(() => store.storeFile(url, r.bodyBytes, DateTime.now().millisecondsSinceEpoch))
          .catchError((Object _) => null);
      return r.bodyBytes;
    } catch (_) {
      return null;
    }
  }
}

/// Kleine Karte mit einer Nadel in der Mitte.
class MapPicture extends StatelessWidget {
  const MapPicture({super.key, required this.client, required this.point, this.height = 150});
  final Client client;
  final Point point;
  final double height;

  static const _zoom = 15, _width = 320.0;

  /// Etwas kleiner als das Original, sonst wirkt die Karte auf feinen Bildschirmen unscharf.
  static const _side = 256 / 1.5;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
        width: _width,
        height: height,
        child: ColoredBox(
            color: const Color(0xFFE6E4DF),
            child: Stack(children: [
              // Ist weniger Platz, fehlt links und rechts gleich viel. Die Nadel bleibt in der Mitte.
              Positioned.fill(
                  child: ClipRect(
                      child: OverflowBox(
                          minWidth: _width,
                          maxWidth: _width,
                          child: Stack(children: [
                            for (final t in tilesAround(point, zoom: _zoom, size: _side, width: _width, height: height))
                              Positioned(
                                  left: _width / 2 + t.left,
                                  top: height / 2 + t.top,
                                  width: _side,
                                  height: _side,
                                  child: FutureBuilder(
                                      key: ValueKey((t.x, t.y)),
                                      future: MapTiles.load(client, _zoom, t.x, t.y),
                                      builder: (_, d) => d.data == null
                                          ? const SizedBox()
                                          : Image.memory(d.data!,
                                              fit: BoxFit.fill,
                                              gaplessPlayback: true,
                                              excludeFromSemantics: true,
                                              errorBuilder: (_, _, _) => const SizedBox()))),
                          ])))),
              // Die Spitze der Nadel zeigt auf den Ort.
              Positioned(
                  left: 0,
                  right: 0,
                  top: height / 2 - 37,
                  child: const Icon(Icons.location_on, size: 40, color: Color(0xFFC62828))),
              Positioned(
                  right: 0,
                  bottom: 0,
                  child: ColoredBox(
                      color: Colors.white.withValues(alpha: 0.8),
                      child: const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                          child: Text('© OpenStreetMap', style: TextStyle(fontSize: 10, color: Colors.black87))))),
            ])));
  }
}

/// Öffnet den Ort in der Karten-App, ohne eine solche im Browser.
Future<void> openMap(Point p, String name) async {
  if (Device.android) {
    try {
      if (await launchUrl(mapsUri(p, name), mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // Dann im Browser.
    }
  }
  await launchUrl(osmUri(p), mode: LaunchMode.externalApplication);
}

/// Ein Standort im Chat.
class PlaceCard extends StatelessWidget {
  const PlaceCard({super.key, required this.event, required this.place, required this.color, this.onLive});
  final Event event;
  final Place place;
  final Color color;

  /// Öffnet den Chat in der Original-App, wo sich ein Live-Standort weiterbewegt.
  final VoidCallback? onLive;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = place, point = p.point, net = event.room.network;
    final soft = t.bodySmall?.copyWith(color: color.withValues(alpha: 0.75));
    final title = p.live ? tr('Live location') : p.name.isEmpty ? tr('Location') : p.name;
    final about = [if (p.live && p.name.isNotEmpty) p.name, if (p.address.isNotEmpty) p.address].join('\n');
    return Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: SizedBox(
            width: 280,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Semantics(
                  button: point != null,
                  onTapHint: point == null ? null : tr('open the map'),
                  child: Material(
                      color: color.withValues(alpha: 0.07),
                      borderRadius: BorderRadius.circular(10),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                          onTap: point == null ? null : () => openMap(point, p.name),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            if (point != null && MapTiles.allowed) MapPicture(client: event.room.client, point: point),
                            Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                child: Row(children: [
                                  Icon(p.live ? Icons.share_location : Icons.location_on_outlined, size: 22, color: color),
                                  const SizedBox(width: 10),
                                  Expanded(
                                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(title,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: t.titleSmall?.copyWith(color: color, fontWeight: FontWeight.w600)),
                                    if (about.isNotEmpty)
                                      Text(about, maxLines: 4, overflow: TextOverflow.ellipsis, style: soft),
                                    if (p.live && net != null)
                                      Text(
                                          point == null
                                              ? tr('Only {0} on your phone shows it.', [net.name])
                                              : tr('This is where it started. Only {0} on your phone shows the movement.', [net.name]),
                                          style: soft),
                                  ])),
                                ])),
                          ])))),
              if (p.live && onLive != null && net != null)
                Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: TextButton.icon(
                        style: TextButton.styleFrom(
                            foregroundColor: color, iconColor: color, backgroundColor: color.withValues(alpha: 0.1)),
                        onPressed: onLive,
                        icon: const Icon(Icons.open_in_new, size: 16),
                        label: Text(tr('View in {0}', [net.name]), maxLines: 1, overflow: TextOverflow.ellipsis))),
            ])));
  }
}

/// Stellt fest, wo man gerade ist, und zeigt es, bevor etwas rausgeht. Liefert den Ort nach „Senden“.
class PlaceSheet extends StatefulWidget {
  const PlaceSheet({super.key, required this.client, required this.to});
  final Client client;

  /// Name des Chats.
  final String to;
  @override
  State<PlaceSheet> createState() => _PlaceSheetState();
}

class _PlaceSheetState extends State<PlaceSheet> {
  Position? _here;
  String? _problem;

  /// Ohne Erlaubnis hilft nur noch der Weg in die Einstellungen.
  bool _denied = false;

  @override
  void initState() {
    super.initState();
    _find();
  }

  Future<void> _find() async {
    if (_problem != null) setState(() => _problem = null);
    final d = Device.instance;
    Position? here;
    String? problem;
    var denied = false;
    try {
      if (Device.android && !await d.askLocation()) {
        denied = true;
        problem = tr('Please allow access to your location.');
      } else {
        here = await d.position();
        if (here == null) {
          problem = kIsWeb
              ? tr('Your location couldn\'t be found. Please check whether the browser is allowed to use it.')
              : tr('Your location couldn\'t be found. It often works better outside or near a window.');
        }
      }
    } on ApiException catch (e) {
      problem = e.message;
    } catch (e, s) {
      Logs().e('Position could not be read', e, s);
      problem = tr('That didn\'t work. Please try again.');
    }
    if (!mounted) return;
    setState(() {
      _here = here;
      _problem = problem;
      _denied = denied;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final here = _here, problem = _problem;
    final point = here == null ? null : (lat: here.lat, lon: here.lon);
    final accuracy = here?.accuracy;
    return SafeArea(
        // Im Querformat reicht die Höhe nicht für alles.
        child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(tr('Send your current location'), style: t.titleLargeStrong),
              const SizedBox(height: 4),
              Text(tr('To {0}', [widget.to]), maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodyMedium),
              const SizedBox(height: 16),
              if (problem != null)
                Text(problem, style: t.bodyLarge)
              else if (point == null)
                Row(children: [
                  const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                  const SizedBox(width: 14),
                  Expanded(child: Text(tr('Finding your location …'), style: t.bodyLarge)),
                ])
              else ...[
                if (MapTiles.allowed)
                  Center(
                      child: ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: MapPicture(client: widget.client, point: point, height: 190))),
                if (accuracy != null)
                  Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(tr('Accurate to about {0} m', [accuracy.ceil()]), style: t.bodyMedium)),
              ],
              const SizedBox(height: 16),
              Row(mainAxisAlignment: MainAxisAlignment.end, spacing: 8, children: [
                TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancel'))),
                if (problem == null)
                  FilledButton(
                      onPressed: point == null ? null : () => Navigator.pop<Point>(context, point), child: Text(tr('Send')))
                else ...[
                  if (_denied) TextButton(onPressed: Device.instance.openSettings, child: Text(tr('Settings'))),
                  FilledButton(onPressed: _find, child: Text(tr('Try again'))),
                ],
              ]),
            ])));
  }
}
