import 'dart:typed_data';

import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:matrix/matrix.dart';
import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../core/networks.dart';

final _cache = <String, Future<Uint8List?>>{};

/// Schon geladene Bilder. So stehen sie beim Scrollen im ersten Bild da und
/// nicht erst nach dem Buchstaben.
final _ready = <String, Uint8List>{};

/// Lädt ein kleines Profilbild. Es bleibt auch nach einem Neustart auf dem Gerät.
Future<Uint8List?> loadAvatar(Client client, Uri mxc) => _cache.putIfAbsent('$mxc', () async {
      final bytes = await _stored(client, mxc) ?? await _fetch(client, mxc);
      if (bytes == null) {
        _cache.remove('$mxc')?.ignore();
      } else {
        _ready['$mxc'] = bytes;
      }
      return bytes;
    });

/// Eigener Name, damit das kleine Bild nie für das Original gehalten wird.
Uri _smallOf(Uri mxc) => mxc.replace(queryParameters: {'avatar': '128'});

Future<Uint8List?> _stored(Client client, Uri mxc) async {
  try {
    final bytes = await client.database.getFile(_smallOf(mxc));
    return bytes == null || bytes.isEmpty ? null : bytes;
  } catch (_) {
    return null;
  }
}

Future<Uint8List?> _fetch(Client client, Uri mxc) async {
  final Uint8List bytes;
  try {
    bytes = (await client.getContentThumbnail(mxc.host, mxc.pathSegments.first, 128, 128, method: Method.crop)).data;
  } catch (_) {
    return null;
  }
  try {
    await client.database.storeFile(_smallOf(mxc), bytes, DateTime.now().millisecondsSinceEpoch);
  } catch (_) {
    // Ohne Platz auf dem Gerät wird es beim nächsten Start wieder geladen.
  }
  return bytes;
}

/// Rundes Profilbild mit kleinem Netzwerk-Zeichen.
class A11Avatar extends StatelessWidget {
  const A11Avatar({super.key, required this.client, required this.name, this.uri, this.network, this.size = 50});
  final Client client;
  final String name;
  final Uri? uri;
  final NetworkStyle? network;
  final double size;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final letters = name.replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '');
    final fallback = ColoredBox(
        color: s.secondaryContainer,
        child: Center(
            child: Text(letters.isEmpty ? '#' : letters.characters.first.toUpperCase(),
                style: TextStyle(fontSize: size * 0.4, fontWeight: FontWeight.w600, color: s.onSecondaryContainer))));
    final n = network;
    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(
              child: ClipOval(
                  child: uri == null
                      ? fallback
                      : FutureBuilder(
                          initialData: _ready['$uri'],
                          future: loadAvatar(client, uri!),
                          builder: (_, d) => d.data == null
                              ? fallback
                              : Image.memory(d.data!,
                                  fit: BoxFit.cover,
                                  gaplessPlayback: true,
                                  frameBuilder: (_, image, frame, now) => now || frame != null ? image : fallback,
                                  errorBuilder: (_, _, _) => fallback)))),
          if (n != null)
            Positioned(
                right: -3,
                bottom: -3,
                child: Container(
                    width: size * 0.42,
                    height: size * 0.42,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                        color: s.surface, shape: BoxShape.circle, border: Border.all(color: s.surface, width: 2)),
                    child: NetworkLogo(n, size: size * 0.31))),
        ]),
      ),
    );
  }
}

/// Profilbild, das sich beim Antippen groß öffnet. Ohne Bild passiert nichts.
class ZoomableAvatar extends StatelessWidget {
  const ZoomableAvatar({super.key, required this.client, required this.name, this.uri, this.network, required this.size});
  final Client client;
  final String name;
  final Uri? uri;
  final NetworkStyle? network;
  final double size;

  @override
  Widget build(BuildContext context) {
    final avatar = A11Avatar(client: client, name: name, uri: uri, network: network, size: size);
    final u = uri;
    if (u == null) return avatar;
    return Semantics(
      button: true,
      label: tr('View profile picture'),
      child: Stack(children: [
        avatar,
        Positioned.fill(
            child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => Navigator.of(context).push(PageRouteBuilder<void>(
                        pageBuilder: (_, _, _) => AvatarViewer(client: client, name: name, uri: u),
                        transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child)))))),
      ]),
    );
  }
}

/// Das Profilbild im Vollbild, mit zwei Fingern vergrößerbar.
class AvatarViewer extends StatefulWidget {
  const AvatarViewer({super.key, required this.client, required this.name, required this.uri});
  final Client client;
  final String name;
  final Uri uri;
  @override
  State<AvatarViewer> createState() => _AvatarViewerState();
}

class _AvatarViewerState extends State<AvatarViewer> {
  // Bis das Original da ist, steht dort das kleine Bild. Lädt es nicht, bleibt das kleine.
  late final _small = loadAvatar(widget.client, widget.uri);
  late final _full = _original();

  Future<Uint8List?> _original() async {
    try {
      return (await widget.client.getContent(widget.uri.host, widget.uri.pathSegments.first)).data;
    } catch (_) {
      return null;
    }
  }

  static const _missing = Center(child: Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48));

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            systemOverlayStyle: SystemUiOverlayStyle.light,
            title: Text(widget.name, maxLines: 1, overflow: TextOverflow.ellipsis)),
        body: Semantics(
          image: true,
          label: tr('Profile picture'),
          child: InteractiveViewer(
            maxScale: 6,
            child: SizedBox.expand(
              child: FutureBuilder(
                future: _small,
                builder: (_, small) => FutureBuilder(
                  future: _full,
                  builder: (_, full) {
                    final bytes = full.data ?? small.data;
                    if (bytes != null) {
                      return Image.memory(bytes,
                          fit: BoxFit.contain, gaplessPlayback: true, errorBuilder: (_, _, _) => _missing);
                    }
                    final done =
                        full.connectionState == ConnectionState.done && small.connectionState == ConnectionState.done;
                    return done ? _missing : const Center(child: CircularProgressIndicator());
                  },
                ),
              ),
            ),
          ),
        ),
      );
}
