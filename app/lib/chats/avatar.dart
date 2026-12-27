import 'dart:typed_data';

import 'package:matrix/matrix.dart';
import 'package:material_ui/material_ui.dart';

import '../core/networks.dart';

final _cache = <String, Future<Uint8List?>>{};

Future<Uint8List?> loadAvatar(Client client, Uri mxc) => _cache.putIfAbsent('$mxc', () async {
      try {
        final r = await client.getContentThumbnail(mxc.host, mxc.pathSegments.first, 128, 128, method: Method.crop);
        return r.data;
      } catch (_) {
        _cache.remove('$mxc');
        return null;
      }
    });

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
                          future: loadAvatar(client, uri!),
                          builder: (_, d) => d.data == null
                              ? fallback
                              : Image.memory(d.data!, fit: BoxFit.cover, gaplessPlayback: true)))),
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
