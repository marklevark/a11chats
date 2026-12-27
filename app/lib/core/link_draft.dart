import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:html_unescape/html_unescape.dart';
import 'package:http/http.dart' as http;
import 'package:matrix/matrix.dart';

import '../chats/image_editor.dart' show decodeLimited, encodeJpeg;
import 'i18n.dart';
import 'search.dart' show linkPattern;
import 'sticker.dart' show uploadPicture;

/// Unter diesem Namen lesen und schreiben die Bridges Linkvorschauen.
const previewKey = 'com.beeper.linkpreviews';

/// Vorschau eines Links, die mit der eigenen Nachricht hinausgeht. WhatsApp und Signal
/// zeigen beim Empfänger nur, was der Absender mitschickt.
class LinkDraft {
  LinkDraft(this.url, {this.title = '', this.text = '', this.video = false, this.image})
      : _ready = null,
        picture = image == null ? null : Future.value(image.bytes);

  /// Eine Vorschau, die schon an einer Nachricht hängt.
  LinkDraft.sent(this.url, Map<String, Object?> content, {this.title = '', this.text = '', this.picture})
      : _ready = content,
        video = false,
        image = null;

  /// So, wie der Link im Text steht.
  final String url;
  final String title, text;
  final bool video;
  final MatrixImageFile? image;

  /// Das Bild zum Anzeigen.
  final Future<Uint8List>? picture;
  final Map<String, Object?>? _ready;
  Future<Object?>? _file;

  /// Inhalt für die Nachricht, [file] ist das verschlüsselt hochgeladene Bild.
  Map<String, Object?> content([Object? file]) =>
      _ready ??
      {
        'matched_url': url,
        'og:url': url,
        'og:title': title,
        if (text.isNotEmpty) 'og:description': text,
        if (video) 'og:type': 'video.other',
        if (file != null && image != null) ...{
          'og:image:type': image!.mimeType,
          'og:image:width': image!.width,
          'og:image:height': image!.height,
          'matrix:image:size': image!.size,
          'beeper:image:encryption': file,
        },
      };

  /// Lädt das Bild hoch, auch für mehrere Chats nur einmal. Klappt das nicht, geht die Vorschau ohne Bild raus.
  Future<Map<String, Object?>> upload(Client client) async {
    final picture = image;
    if (picture == null) return content();
    try {
      return content(await (_file ??= uploadPicture(client, picture, body: '').then((c) => c['file']))
          .timeout(const Duration(seconds: 20)));
    } catch (e, s) {
      _file = null;
      Logs().w('Picture of a link could not be uploaded', e, s);
      return content();
    }
  }
}

/// Ergänzt den Inhalt einer Nachricht um die Vorschau, sobald sie geladen ist.
Future<Map<String, dynamic>> withLink(Client client, Map<String, dynamic> content, Future<LinkDraft?>? link) async {
  final draft = await link;
  return {...content, if (draft != null) previewKey: [await draft.upload(client)]};
}

/// Vorschauen einer Nachricht, deren Link auch in [text] noch steht.
List<Object?>? keptPreviews(Map<String, Object?> content, String text) {
  final all = content[previewKey];
  if (all is! List) return null;
  final kept = [
    for (final p in all)
      if (p is Map && p['matched_url'] is String && p['matched_url'] != '' && text.contains(p['matched_url'] as String)) p,
  ];
  return kept.isEmpty ? null : kept;
}

/// Der erste Link im Text. Satzzeichen am Ende gehören nicht dazu.
String? firstLink(String text) => linkPattern.firstMatch(text)?[0]!.replaceFirst(RegExp(r'''[.,;:!?'*_~]+$'''), '');

/// Lädt die Vorschau zu dem, was gerade geschrieben wird.
class LinkWatcher extends ChangeNotifier {
  /// Im Test ohne Internet.
  @visibleForTesting
  static Future<LinkDraft?> Function(String url) load = loadLink;

  /// Der Link, um den es gerade geht, und seine Vorschau, sobald sie da ist.
  String? url;
  LinkDraft? draft;
  bool loading = false;

  Future<LinkDraft?>? _future;
  Timer? _wait;
  bool _gone = false;

  /// Vorschauen, die niemand mitschicken will.
  final _closed = <String>{};

  /// Nach jeder Änderung am Text. [known] ist die Vorschau, die beim Bearbeiten schon da ist.
  void watch(String text, {LinkDraft? known}) {
    if (text.trim().isEmpty) _closed.clear();
    final next = firstLink(text);
    // Beim Bearbeiten steht der Text schon da, bevor die alte Vorschau bekannt ist.
    if (next == url && (next == null || known?.url != next || _future != null)) return;
    _wait?.cancel();
    url = next;
    draft = null;
    _future = null;
    loading = false;
    if (next == null || _closed.contains(next)) return;
    if (known != null && known.url == next) {
      draft = known;
      _future = Future.value(known);
      return;
    }
    // Erst wenn das Tippen kurz ruht, sonst ginge für jeden Buchstaben eine Anfrage raus.
    _wait = Timer(const Duration(milliseconds: 600), () {
      _start(next);
      notifyListeners();
    });
  }

  Future<LinkDraft?> _start(String link) {
    _wait?.cancel();
    loading = true;
    final future = _future = load(link);
    future.then((d) {
      if (_gone || !identical(future, _future)) return;
      loading = false;
      draft = d;
      notifyListeners();
    });
    return future;
  }

  /// Ohne Vorschau senden.
  void close() {
    if (url case final u?) _closed.add(u);
    _wait?.cancel();
    draft = null;
    _future = null;
    loading = false;
    notifyListeners();
  }

  /// Die Vorschau zum Verschicken. Lädt sie noch, wartet die Nachricht darauf.
  Future<LinkDraft?>? take() => switch (url) {
        null => null,
        final u when _closed.contains(u) => null,
        final u => _future ?? _start(u),
      };

  @override
  void dispose() {
    _gone = true;
    _wait?.cancel();
    super.dispose();
  }
}

const _pageLimit = 2 * 1024 * 1024, _imageLimit = 8 * 1024 * 1024;

/// Längste Seite des Vorschaubilds.
const _side = 800;

/// Ruft die Seite hinter [url] auf und liest Titel, Text und Bild. Null, wenn sie nichts hergibt.
/// Im Browser geht das nicht, dort sperren fremde Seiten den Zugriff.
Future<LinkDraft?> loadLink(String url, {http.Client? client}) async {
  if (kIsWeb && client == null) return null;
  final web = client ?? http.Client();
  try {
    final page = await _get(web, Uri.parse(url), 'text/html,application/xhtml+xml', _pageLimit, html: true)
        .timeout(const Duration(seconds: 7));
    if (page == null || !page.type.contains('html')) return null;
    final found = readPage(_text(page.bytes, page.type), page.url);
    MatrixImageFile? image;
    for (final u in found.images.take(2)) {
      image = await _picture(web, u).timeout(const Duration(seconds: 5)).catchError((Object _) => null);
      if (image != null) break;
    }
    if (found.title.isEmpty && found.text.isEmpty && image == null) return null;
    return LinkDraft(url,
        // Ohne Titel lässt Signal die Vorschau weg.
        title: found.title.isEmpty ? page.url.host.replaceFirst('www.', '') : found.title,
        text: found.text,
        video: found.video,
        image: image);
  } catch (e) {
    // Die Adresse gehört nicht ins Protokoll, in der Meldung stünde sie.
    Logs().i('No link preview: ${e.runtimeType}');
    return null;
  } finally {
    // Bricht auch ab, was noch lädt.
    if (client == null) web.close();
  }
}

/// Nur öffentliche Adressen. Was im eigenen Netz steht, geht den Empfänger nichts an.
@visibleForTesting
bool isPublic(Uri u) {
  final host = u.host.toLowerCase();
  if (!const {'http', 'https'}.contains(u.scheme) || u.userInfo.isNotEmpty) return false;
  if (!host.contains('.') || host.contains(':')) return false;
  if (RegExp(r'\.(local|localhost|lan|home|internal|intranet|home\.arpa)\.?$').hasMatch(host)) return false;
  if (!RegExp(r'^[\d.]+$').hasMatch(host)) return true;
  final List<int> ip;
  try {
    ip = Uri.parseIPv4Address(host);
  } on FormatException {
    return false;
  }
  return !(const {0, 10, 127}.contains(ip[0]) ||
      ip[0] >= 224 ||
      ip[0] == 100 && ip[1] >= 64 && ip[1] < 128 ||
      ip[0] == 169 && ip[1] == 254 ||
      ip[0] == 172 && ip[1] >= 16 && ip[1] < 32 ||
      ip[0] == 192 && ip[1] == 168);
}

/// Lädt höchstens [limit] Bytes. Von einer Seite genügt der Kopf, alles andere muss ganz ankommen.
Future<({Uri url, String type, Uint8List bytes})?> _get(http.Client web, Uri url, String accept, int limit,
    {bool html = false}) async {
  for (var hop = 0; hop < 6; hop++) {
    if (!isPublic(url)) return null;
    final reply = await web.send(http.Request('GET', url)
      ..followRedirects = false
      ..headers.addAll({
        // Viele Seiten geben ihre Vorschau nur an bekannte Messenger heraus. Signal meldet sich ebenso.
        'User-Agent': 'WhatsApp/2',
        'Accept': accept,
        'Accept-Language': '$language,en;q=0.5',
      }));
    final to = reply.headers['location'];
    if (const {301, 302, 303, 307, 308}.contains(reply.statusCode) && to != null) {
      reply.stream.listen(null).cancel().ignore();
      url = url.resolve(to);
      continue;
    }
    if (reply.statusCode != 200) {
      reply.stream.listen(null).cancel().ignore();
      return null;
    }
    final bytes = BytesBuilder(copy: false);
    var tail = '';
    await for (final part in reply.stream) {
      bytes.add(part);
      if (html) {
        tail += latin1.decode(part).toLowerCase();
        if (bytes.length > limit || tail.contains('</head')) break;
        if (tail.length > 6) tail = tail.substring(tail.length - 6);
      } else if (bytes.length > limit) {
        return null;
      }
    }
    return (url: url, type: (reply.headers['content-type'] ?? '').toLowerCase(), bytes: bytes.takeBytes());
  }
  return null;
}

String _text(Uint8List bytes, String type) {
  final charset = RegExp(r'''charset\s*=\s*["']?([\w-]+)''', caseSensitive: false);
  final start = latin1.decode(Uint8List.sublistView(bytes, 0, bytes.length < 4096 ? bytes.length : 4096));
  final name = (charset.firstMatch(type) ?? charset.firstMatch(start))?[1]?.toLowerCase();
  return const {'iso-8859-1', 'iso-8859-15', 'latin1', 'windows-1252'}.contains(name)
      ? latin1.decode(bytes)
      : utf8.decode(bytes, allowMalformed: true);
}

final _tag = RegExp(r'''<(meta|link|title)\b((?:"[^"]*"|'[^']*'|[^>"'])*)>''', caseSensitive: false);
final _attribute = RegExp(r'''([a-z:_-]+)\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s"'>]+))''', caseSensitive: false);

/// Was eine Seite über sich sagt. Bilder stehen in der Reihenfolge, in der sie taugen.
@visibleForTesting
({String title, String text, bool video, List<Uri> images}) readPage(String html, Uri base) {
  final unescape = HtmlUnescape();
  String clean(String s, int most) {
    final text = unescape.convert(s).replaceAll(RegExp(r'\s+'), ' ').trim();
    return text.runes.length <= most ? text : '${String.fromCharCodes(text.runes.take(most)).trimRight()}…';
  }

  final meta = <String, String>{};
  String title = '', icon = '';
  for (final m in _tag.allMatches(html)) {
    if (m[1]!.toLowerCase() == 'title') {
      final end = html.indexOf(RegExp('</title', caseSensitive: false), m.end);
      if (title.isEmpty && end > 0) title = html.substring(m.end, end);
      continue;
    }
    final a = {for (final x in _attribute.allMatches(m[2]!)) x[1]!.toLowerCase(): x[2] ?? x[3] ?? x[4] ?? ''};
    if (a['rel']?.toLowerCase().contains('apple-touch-icon') ?? false) icon = a['href'] ?? '';
    final key = (a['property'] ?? a['name'])?.toLowerCase(), value = a['content']?.trim() ?? '';
    if (key != null && value.isNotEmpty) meta.putIfAbsent(key, () => value);
  }
  final images = <Uri>{};
  for (final link in [
    meta['og:image:secure_url'],
    meta['og:image'],
    meta['og:image:url'],
    meta['twitter:image'],
    meta['twitter:image:src'],
    icon,
  ]) {
    final u = link == null || link.isEmpty ? null : Uri.tryParse(unescape.convert(link).trim());
    if (u != null) images.add(base.resolveUri(u));
  }
  return (
    title: clean(meta['og:title'] ?? meta['twitter:title'] ?? title, 200),
    text: clean(meta['og:description'] ?? meta['twitter:description'] ?? meta['description'] ?? '', 300),
    video: meta['og:type']?.startsWith('video') ?? false,
    images: images.toList(),
  );
}

/// Das Vorschaubild als kleines JPEG, das alle Netzwerke annehmen.
Future<MatrixImageFile?> _picture(http.Client web, Uri url) async {
  final data = await _get(web, url, 'image/jpeg,image/png,image/webp,image/*;q=0.5', _imageLimit);
  if (data == null) return null;
  final image = await decodeLimited(data.bytes, _side);
  final (w, h) = (image.width, image.height);
  try {
    // Zählpixel und winzige Symbole.
    if (w < 48 || h < 48) return null;
    final recorder = ui.PictureRecorder();
    // JPEG kennt keine Durchsicht, ohne Hintergrund würde sie schwarz.
    ui.Canvas(recorder)
      ..drawColor(const ui.Color(0xFFFFFFFF), ui.BlendMode.src)
      ..drawImage(image, ui.Offset.zero, ui.Paint());
    final picture = recorder.endRecording();
    final flat = await picture.toImage(w, h);
    picture.dispose();
    final pixels = await flat.toByteData();
    flat.dispose();
    final bytes = await compute(encodeJpeg, (pixels: pixels!, width: w, height: h));
    return MatrixImageFile(bytes: bytes, name: 'link.jpg', mimeType: 'image/jpeg', width: w, height: h);
  } finally {
    image.dispose();
  }
}
