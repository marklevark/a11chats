import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

/// Grenze des Cloudflare-Tunnels je Datei, mit Reserve.
const uploadLimit = 95 * 1024 * 1024;

Future<String> tempPath(String name) async =>
    '${(await getTemporaryDirectory()).path}/$name-${DateTime.now().millisecondsSinceEpoch}';

/// Liest eine Zwischendatei und entfernt sie, damit nichts unverschlüsselt liegen bleibt.
Future<Uint8List> takeFile(String path) async {
  final f = File(path);
  final bytes = await f.readAsBytes();
  await f.delete();
  return bytes;
}
