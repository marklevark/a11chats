import 'dart:typed_data';

import 'package:matrix/matrix.dart';
import 'package:material_ui/material_ui.dart';

import '../core/networks.dart';

final _cache = <String, Future<Uint8List?>>{};

Future<Uint8List?> _load(Client client, Uri mxc) => _cache.putIfAbsent('$mxc', () async {
      try {
        final r = await client.getContentThumbnail(mxc.host, mxc.pathSegments.first, 128, 128, method: Method.crop);
        return r.data;
      } catch (_) {
        _cache.remove('$mxc');
        return null;
      }
    });

/// Profilbild als weiches Quadrat, mit kleinem Netzwerk-Zeichen.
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
              child: ClipRRect(
                  borderRadius: BorderRadius.circular(size * 0.32),
                  child: uri == null
                      ? fallback
                      : FutureBuilder(
                          future: _load(client, uri!),
                          builder: (_, d) => d.data == null
                              ? fallback
                              : Image.memory(d.data!, fit: BoxFit.cover, gaplessPlayback: true)))),
          if (n != null)
            Positioned(
                right: -3,
                bottom: -3,
                child: Container(
                    width: size * 0.4,
                    height: size * 0.4,
                    decoration: BoxDecoration(
                        color: n.color, shape: BoxShape.circle, border: Border.all(color: s.surface, width: 2)),
                    child: Icon(n.icon, size: size * 0.22, color: Colors.white))),
        ]),
      ),
    );
  }
}
