import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:matrix/matrix.dart' hide Device;
import 'package:material_ui/material_ui.dart';

import '../core/account.dart';
import '../core/device.dart';
import '../core/i18n.dart';
import '../core/sticker.dart';
import '../core/store.dart';
import '../parts.dart';
import 'media.dart';
import 'sticker_import.dart';

/// Sticker und GIFs werden als fertiger Nachrichteninhalt gemerkt und beim
/// Senden nur noch einmal verschickt, ohne sie neu hochzuladen. Was nur die
/// Sammlung betrifft, bleibt dabei weg.
Future<void> sendStored(Room room, Map<String, dynamic> item, {Event? inReplyTo}) {
  final content = {...item}
    ..remove('kind')
    ..remove('from')
    ..remove('favorite');
  return item['kind'] == 'gif'
      ? room.sendEvent(content, inReplyTo: inReplyTo)
      : sendStickerContent(room, content, inReplyTo: inReplyTo);
}

bool isGif(Event e) => e.messageType == MessageTypes.Image && e.attachmentMimetype == 'image/gif';

Future<void> rememberSticker(AccountService account, Event e) async {
  final c = e.content;
  final item = <String, dynamic>{
    'kind': isGif(e) ? 'gif' : 'sticker',
    'body': isGif(e) ? 'GIF' : tr('Sticker'),
    if (isGif(e)) 'msgtype': MessageTypes.Image,
    'info': c['info'],
    if (c['file'] != null) 'file': c['file'] else 'url': c['url'],
  };
  await account.store.addStickers([item]);
}

/// Lädt ein Bild hoch und macht daraus einen Eintrag der Sammlung. [from] ist der
/// Name der Datei bei WhatsApp, damit sie nicht zweimal angeboten wird.
Future<Map<String, dynamic>> uploadSticker(Client client, MatrixFile file, {required bool gif, String? from}) async => {
      'kind': gif ? 'gif' : 'sticker',
      'from': ?from,
      if (gif) 'msgtype': MessageTypes.Image,
      ...await uploadPicture(client, file, body: gif ? 'GIF' : 'Sticker'),
    };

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
        if (mounted) setState(() => _error = tr('The GIF search isn\'t responding.'));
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
      if (f.keep) await widget.account.store.addStickers([item]);
      if (mounted) Navigator.pop(context, item);
    } catch (e, s) {
      Logs().e('Sticker could not be prepared', e, s);
      if (mounted) setState(() => _error = tr('The image couldn\'t be used.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _menu(Map<String, dynamic> item) async {
    final favorite = Store.isFavorite(item);
    final action = await showModalBottomSheet<Future<void> Function()>(
        context: context,
        showDragHandle: true,
        builder: (c) => SafeArea(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
              ListTile(
                  leading: Icon(favorite ? Icons.star : Icons.star_outline),
                  title: Text(favorite ? tr('Remove from favorites') : tr('Add to favorites')),
                  onTap: () => Navigator.pop(
                      c, () => _change(() => widget.account.store.setFavorite(item, !favorite)))),
              ListTile(
                  leading: const Icon(Icons.delete_outline),
                  title: Text(tr('Remove from collection')),
                  onTap: () => Navigator.pop(c, () => _remove(item))),
            ])));
    if (mounted) await action?.call();
  }

  Future<void> _remove(Map<String, dynamic> item) async {
    final yes = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
              title: Text(tr('Remove from collection?')),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
                TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('Remove'))),
              ],
            ));
    if (yes == true && mounted) await _change(() => widget.account.store.removeSticker(item));
  }

  Future<void> _change(Future<void> Function() action) async {
    setState(() => _error = null);
    try {
      await action();
    } catch (e, s) {
      Logs().e('Sticker collection could not be changed', e, s);
      if (mounted) setState(() => _error = tr('The change couldn\'t be saved.'));
    }
    if (mounted) setState(() {});
  }

  Widget _stored(Map<String, dynamic> item) => InkWell(
      onTap: () => Navigator.pop(context, item),
      onLongPress: () => _menu(item),
      onSecondaryTap: () => _menu(item),
      // Rückt ein Sticker an eine andere Stelle, bliebe sonst kurz das alte Bild stehen.
      child: StoredImage(
          key: ValueKey((item['file'] as Map?)?['url'] ?? item['url']),
          client: widget.account.client,
          content: item));

  Widget _title(String text) => SliverToBoxAdapter(
      child: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Semantics(header: true, child: Text(text, style: Theme.of(context).textTheme.titleSmallStrong))));

  Widget _grid(List<Widget> children) => SliverPadding(
      padding: const EdgeInsets.only(bottom: 16),
      sliver: SliverGrid.extent(maxCrossAxisExtent: 96, mainAxisSpacing: 8, crossAxisSpacing: 8, children: children));

  Widget _tile(String text, VoidCallback onTap) => OutlinedButton(
      style: OutlinedButton.styleFrom(
          padding: EdgeInsets.zero, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
      onPressed: _busy ? null : onTap,
      child: Text(text, textAlign: TextAlign.center));

  @override
  Widget build(BuildContext context) {
    final items = widget.account.store.stickers;
    final favorites = items.where(Store.isFavorite).toList();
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
                      decoration: InputDecoration(
                          isDense: true, prefixIcon: Icon(Icons.search), hintText: tr('Search GIFs on Giphy')))),
            if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            if (_busy) const LinearProgressIndicator(),
            Expanded(
                child: CustomScrollView(slivers: [
              if (searching)
                _grid([
                  for (final g in _found)
                    InkWell(
                        onTap: _busy
                            ? null
                            : () => _take(() async => (
                                  file: await asGif(await http.readBytes(Uri.parse(g.full))),
                                  gif: true,
                                  keep: false
                                )),
                        child: Image.network(g.preview, fit: BoxFit.cover)),
                ])
              else ...[
                if (favorites.isNotEmpty) ...[
                  _title(tr('Favorites')),
                  _grid([for (final i in favorites) _stored(i)]),
                  _title(tr('Collection')),
                ],
                _grid([
                  _tile(
                      tr('Your\nimage'),
                      () => _take(() async {
                            final f = (await FilePicker.pickFiles(type: FileType.image)).firstOrNull;
                            if (f == null) return null;
                            final bytes = await f.readAsBytes();
                            final gif = pictureType(bytes) == 'image/gif';
                            return (file: gif ? await asGif(bytes) : await asSticker(bytes), gif: gif, keep: true);
                          })),
                  if (Device.android)
                    _tile(tr('From\nWhatsApp'), () async {
                      await Navigator.of(context).push<void>(
                          MaterialPageRoute(builder: (_) => StickerImportPage(account: widget.account)));
                      if (mounted) setState(() {});
                    }),
                  for (final i in items)
                    if (!Store.isFavorite(i)) _stored(i),
                ]),
              ],
            ])),
            if (items.isEmpty && !searching)
              Padding(
                  padding: EdgeInsets.only(bottom: 24),
                  child: Text(
                      kIsWeb
                          ? tr('Right-click or long press a sticker or GIF in a chat to save it here.')
                          : tr('Long press a sticker or GIF in a chat to save it here.'),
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
