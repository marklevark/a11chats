import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path_provider/path_provider.dart';

/// Grenze des Cloudflare-Tunnels je Datei, mit Reserve.
const uploadLimit = 95 * 1024 * 1024;

/// Eine Datei vom Gerät. Gelesen wird sie erst beim Senden.
class LocalFile {
  const LocalFile(this.name, {this.mime = '', required this.length, required this.read, this.origin});
  final String name, mime;
  final Future<int?> Function() length;
  final Future<Uint8List> Function() read;

  /// Adresse, unter der sie sich später auf dem Gerät öffnen lässt. Hängt von der Art der Nachricht ab.
  final Future<String?> Function(String type)? origin;

  bool get picture => mime.startsWith('image/');
}

Future<String> tempPath(String name) async =>
    '${(await getTemporaryDirectory()).path}/$name-${DateTime.now().millisecondsSinceEpoch}';

/// Liest eine Zwischendatei und entfernt sie, damit nichts unverschlüsselt liegen bleibt.
Future<Uint8List> takeFile(String path) async {
  final f = File(path);
  final bytes = await f.readAsBytes();
  await f.delete();
  return bytes;
}

var _clips = 0;

/// Zwischendatei für ein Video, das gerade abgespielt wird. Mehrere können zugleich entstehen.
Future<String> clipPath() => tempPath('clip${_clips++}');

/// So nennt das Kamera-Plugin seine Zwischendateien, und so [clipPath].
final _capture = RegExp(r'^((CAP|REC).*\.(jpg|mp4)|clip\d+-\d+)$');

/// Entfernt Aufnahmen und Videos, die liegen blieben, weil Android die App mittendrin beendet hat.
Future<void> clearCaptures() async {
  if (kIsWeb) return;
  await for (final f in (await getTemporaryDirectory()).list()) {
    if (f is File && _capture.hasMatch(f.uri.pathSegments.last)) await f.delete();
  }
}

/// Entfernt eine Aufnahme, die niemand mehr braucht. Im Browser liegt sie nur im Speicher.
Future<void> dropFile(String path) async {
  if (!kIsWeb) await File(path).delete();
}
