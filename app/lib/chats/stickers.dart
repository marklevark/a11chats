import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:matrix/matrix.dart';
import 'package:material_ui/material_ui.dart';

import '../core/account.dart';
import 'media.dart';

/// Sticker und GIFs werden als fertiger Nachrichteninhalt gemerkt und beim
/// Senden nur noch einmal verschickt, ohne sie neu hochzuladen.
Future<void> sendSticker(Room room, Map<String, dynamic> content) {
  final gif = content['kind'] == 'gif';
  return room.sendEvent({...content}..remove('kind'), type: gif ? EventTypes.Message : EventTypes.Sticker);
}

bool isGif(Event e) => e.messageType == MessageTypes.Image && e.attachmentMimetype == 'image/gif';

Future<void> rememberSticker(AccountService account, Event e) async {
  final c = e.content;
  final item = <String, dynamic>{
    'kind': isGif(e) ? 'gif' : 'sticker',
    'body': isGif(e) ? 'GIF' : 'Sticker',
    if (isGif(e)) 'msgtype': MessageTypes.Image,
    'info': c['info'],
    if (c['file'] != null) 'file': c['file'] else 'url': c['url'],
  };
  await account.store.addSticker(item);
}

/// Lädt ein Bild verschlüsselt hoch und macht daraus einen Sticker oder ein GIF.
Future<Map<String, dynamic>> uploadSticker(Client client, MatrixFile file, {required bool gif}) async {
  final sealed = await file.encrypt();
  final url = await client.uploadContent(sealed.data, filename: 'crypt', contentType: 'application/octet-stream');
  return {
    'kind': gif ? 'gif' : 'sticker',
    'body': gif ? 'GIF' : 'Sticker',
    if (gif) 'msgtype': MessageTypes.Image,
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

class StickerSheet extends StatefulWidget {
  const StickerSheet({super.key, required this.account});
  final AccountService account;
  @override
  State<StickerSheet> createState() => _StickerSheetState();
}

class _StickerSheetState extends State<StickerSheet> {
  final _query = TextEditingController();
  List<({String preview, String full})> _found = const [];
  Timer? _wait;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _query.dispose();
    _wait?.cancel();
    super.dispose();
  }

  void _search(String q) {
    _wait?.cancel();
    if (q.trim().isEmpty) return setState(() => _found = const []);
    _wait = Timer(const Duration(milliseconds: 500), () async {
      try {
        final r = await http.get(Uri.https('api.giphy.com', '/v1/gifs/search', {
          'api_key': widget.account.store.giphyKey,
          'q': q.trim(),
          'limit': '24',
          'rating': 'pg-13',
          'lang': 'de',
        }));
        final data = (jsonDecode(r.body) as Map)['data'] as List;
        String url(Object? g, String size) => (((g as Map)['images'] as Map)[size] as Map)['url'] as String;
        if (!mounted) return;
        setState(() {
          _error = null;
          _found = [for (final g in data) (preview: url(g, 'fixed_width_small'), full: url(g, 'fixed_width'))];
        });
      } catch (_) {
        if (mounted) setState(() => _error = 'Die GIF-Suche antwortet nicht.');
      }
    });
  }

  Future<void> _take(Future<({MatrixFile file, bool gif, bool keep})?> Function() source) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final f = await source();
      if (f == null) return;
      final item = await uploadSticker(widget.account.client, f.file, gif: f.gif);
      if (f.keep) await widget.account.store.addSticker(item);
      if (mounted) Navigator.pop(context, item);
    } catch (e, s) {
      Logs().e('Sticker konnte nicht vorbereitet werden', e, s);
      if (mounted) setState(() => _error = 'Das Bild konnte nicht verwendet werden.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(Map<String, dynamic> item) async {
    final yes = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
              title: const Text('Aus der Sammlung entfernen?'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Abbrechen')),
                TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Entfernen')),
              ],
            ));
    if (yes != true) return;
    await widget.account.store.removeSticker(item);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.account.store.stickers;
    final canSearch = widget.account.store.giphyKey.isNotEmpty;
    final searching = _found.isNotEmpty;
    return SafeArea(
      child: SizedBox(
        height: 380,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(children: [
            if (canSearch)
              Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextField(
                      controller: _query,
                      onChanged: _search,
                      decoration: const InputDecoration(
                          isDense: true, prefixIcon: Icon(Icons.search), hintText: 'GIFs bei Giphy suchen'))),
            if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            if (_busy) const LinearProgressIndicator(),
            Expanded(
                child: GridView.extent(maxCrossAxisExtent: 96, mainAxisSpacing: 8, crossAxisSpacing: 8, children: [
              if (searching)
                for (final g in _found)
                  InkWell(
                      onTap: _busy
                          ? null
                          : () => _take(() async => (
                                file: MatrixImageFile(
                                    bytes: await http.readBytes(Uri.parse(g.full)), name: 'gif.gif', mimeType: 'image/gif'),
                                gif: true,
                                keep: false
                              )),
                      child: Image.network(g.preview, fit: BoxFit.cover))
              else ...[
                OutlinedButton(
                    style: OutlinedButton.styleFrom(
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                    onPressed: _busy
                        ? null
                        : () => _take(() async {
                              final f = (await FilePicker.pickFiles(type: FileType.image)).firstOrNull;
                              if (f == null) return null;
                              final file = MatrixFile.fromMimeType(bytes: await f.readAsBytes(), name: f.name);
                              return (file: file, gif: file.mimeType == 'image/gif', keep: true);
                            }),
                    child: const Text('Eigenes\nBild', textAlign: TextAlign.center)),
                for (final i in items)
                  InkWell(
                      onTap: () => Navigator.pop(context, i),
                      onLongPress: () => _remove(i),
                      child: StoredImage(client: widget.account.client, content: i)),
              ],
            ])),
            if (items.isEmpty && !searching)
              const Padding(
                  padding: EdgeInsets.only(bottom: 24),
                  child: Text('Halte im Chat einen Sticker oder ein GIF gedrückt, um es hier zu merken.',
                      textAlign: TextAlign.center)),
          ]),
        ),
      ),
    );
  }
}

/// Zeigt einen gemerkten Sticker.
class StoredImage extends StatelessWidget {
  const StoredImage({super.key, required this.client, required this.content});
  final Client client;
  final Map<String, dynamic> content;
  @override
  Widget build(BuildContext context) => FutureBuilder(
      future: loadStored(client, content),
      builder: (_, d) => d.data == null
          ? Center(child: Icon(d.hasError ? Icons.broken_image_outlined : Icons.hourglass_empty))
          : Image.memory(d.data!, fit: BoxFit.contain, gaplessPlayback: true));
}
