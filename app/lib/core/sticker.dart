import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:matrix/matrix.dart';

import 'networks.dart';
import 'outbox.dart' show imageSize;

/// Größer zeigt kein Netzwerk einen Sticker an.
const _side = 512;

/// Was ein Bild aus der Tastatur ist.
enum Picture { sticker, gif, photo }

/// Dateiart anhand des Inhalts. Tastaturen melden eigene Arten wie image/webp.wasticker.
String? pictureType(Uint8List b) {
  bool has(int at, List<int> magic) {
    if (b.length < at + magic.length) return false;
    for (final (i, m) in magic.indexed) {
      if (b[at + i] != m) return false;
    }
    return true;
  }

  if (has(0, 'RIFF'.codeUnits) && has(8, 'WEBP'.codeUnits)) return 'image/webp';
  if (has(0, const [0x89, 0x50, 0x4E, 0x47])) return 'image/png';
  if (has(0, 'GIF8'.codeUnits)) return 'image/gif';
  if (has(0, const [0xFF, 0xD8, 0xFF])) return 'image/jpeg';
  return null;
}

/// Die Tastatur bietet auch Bildschirmfotos aus der Zwischenablage an. Die sind
/// PNG wie viele Sticker, haben aber keine durchsichtigen Stellen.
Future<Picture> pictureKind(Uint8List bytes) async => switch (pictureType(bytes)) {
      'image/webp' => Picture.sticker,
      'image/gif' => Picture.gif,
      'image/png' when await _transparent(bytes) => Picture.sticker,
      _ => Picture.photo,
    };

Future<bool> _transparent(Uint8List bytes) async {
  final image = await _decode(bytes, 64, 64);
  try {
    final pixels = (await image.toByteData())!;
    for (var i = 3; i < pixels.lengthInBytes; i += 4) {
      if (pixels.getUint8(i) < 250) return true;
    }
    return false;
  } finally {
    image.dispose();
  }
}

Future<ui.Image> _decode(Uint8List bytes, int width, int height) async {
  final codec = await ui.instantiateImageCodec(bytes, targetWidth: width, targetHeight: height);
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
}

Future<bool> _animated(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes);
  try {
    return codec.frameCount > 1;
  } finally {
    codec.dispose();
  }
}

/// Macht aus einem Bild einen Sticker, den alle Netzwerke annehmen: WebP oder PNG und
/// nicht zu groß. Die Maße müssen dabeistehen, sonst zeigt WhatsApp ihn nicht richtig.
Future<MatrixImageFile> asSticker(Uint8List bytes) async {
  final type = pictureType(bytes);
  final size = await imageSize(bytes);
  final w = size['w'] ?? 0, h = size['h'] ?? 0;
  if (w == 0 || h == 0) throw const FormatException('Not an image');
  final fits = w <= _side && h <= _side;
  if (type == 'image/webp' || type == 'image/png') {
    // Bewegte Sticker blieben beim Umwandeln stehen.
    if (fits || await _animated(bytes)) {
      return MatrixImageFile(
          bytes: bytes, name: 'sticker.${type!.split('/').last}', mimeType: type, width: w, height: h);
    }
  }
  final scale = fits ? 1.0 : _side / (w > h ? w : h);
  int scaled(int x) => (x * scale).round().clamp(1, _side);
  final image = await _decode(bytes, scaled(w), scaled(h));
  try {
    final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    return MatrixImageFile(
        bytes: png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
        name: 'sticker.png',
        mimeType: 'image/png',
        width: image.width,
        height: image.height);
  } finally {
    image.dispose();
  }
}

Future<MatrixImageFile> asGif(Uint8List bytes) async {
  final size = await imageSize(bytes);
  return MatrixImageFile(bytes: bytes, name: 'gif.gif', mimeType: 'image/gif', width: size['w'], height: size['h']);
}

/// Lädt ein Bild verschlüsselt hoch und liefert den Inhalt der Nachricht dazu.
Future<Map<String, dynamic>> uploadPicture(Client client, MatrixFile file, {required String body}) async {
  final sealed = await file.encrypt();
  final url = await client.uploadContent(sealed.data, filename: 'crypt', contentType: 'application/octet-stream');
  return {
    'body': body,
    'info': file.info,
    'file': {
      'url': '$url',
      'mimetype': file.mimeType,
      'v': 'v2',
      'key': {'alg': 'A256CTR', 'ext': true, 'k': sealed.k, 'key_ops': ['encrypt', 'decrypt'], 'kty': 'oct'},
      'iv': sealed.iv,
      'hashes': {'sha256': sealed.sha256},
    },
  };
}

/// Verschickt einen schon hochgeladenen Sticker. Netzwerke ohne Sticker lehnen ihn ab,
/// dort kommt er als Bild an.
Future<EventId?> sendStickerContent(Room room, Map<String, Object?> content, {String? txid, Event? inReplyTo}) {
  final native = room.canSendType(EventTypes.Sticker);
  return room.sendEvent({...content, if (!native) 'msgtype': MessageTypes.Image},
      type: native ? EventTypes.Sticker : EventTypes.Message, txid: txid, inReplyTo: inReplyTo);
}
