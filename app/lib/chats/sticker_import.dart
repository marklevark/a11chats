import 'dart:typed_data';

import 'package:matrix/matrix.dart' show Logs;
import 'package:material_ui/material_ui.dart';

import '../core/account.dart';
import '../core/device.dart';
import '../core/i18n.dart';
import '../core/sticker.dart';
import '../core/store.dart';
import '../parts.dart';
import 'stickers.dart';

/// Übernimmt Sticker, die WhatsApp auf dem Handy abgelegt hat, in die Sammlung.
/// Im Ordner liegen auch empfangene, deshalb wählt man sie einzeln aus.
class StickerImportPage extends StatefulWidget {
  const StickerImportPage({super.key, required this.account});
  final AccountService account;
  @override
  State<StickerImportPage> createState() => _StickerImportPageState();
}

class _StickerImportPageState extends State<StickerImportPage> {
  /// Null, solange kein Ordner freigegeben ist.
  List<DeviceSticker>? _all;
  final _chosen = <DeviceSticker>{};
  bool _loading = true;

  /// So viele sind schon übernommen, während es läuft.
  int? _done;

  Store get _store => widget.account.store;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    List<DeviceSticker>? all;
    try {
      all = await Device.instance.stickers();
    } catch (e, s) {
      Logs().e('Stickers could not be listed', e, s);
    }
    if (!mounted) return;
    final known = {for (final s in _store.stickers) s['from']};
    setState(() {
      _loading = false;
      _all = all?.where((s) => !known.contains(s.name)).toList();
    });
  }

  Future<void> _choose() async {
    if (!await Device.instance.askStickerFolder() || !mounted) return;
    setState(() => _loading = true);
    await _load();
  }

  void _toggle(DeviceSticker s) {
    if (_chosen.remove(s)) return setState(() {});
    if (_store.stickers.length + _chosen.length >= Store.stickerLimit) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(tr('Your collection can hold up to {0} stickers. Long press one to remove it.',
              ['${Store.stickerLimit}']))));
      return;
    }
    setState(() => _chosen.add(s));
  }

  /// Läuft weiter, auch wenn man die Seite schon verlässt.
  Future<void> _add() async {
    final messenger = ScaffoldMessenger.of(context);
    final account = widget.account, chosen = _all!.where(_chosen.contains).toList();
    setState(() => _done = 0);
    final items = <Map<String, dynamic>>[];
    var failed = 0;
    await account.outbox.during(() async {
      for (final s in chosen) {
        try {
          final bytes = await Device.instance.readSticker(s);
          items.add(await uploadSticker(account.client, await asSticker(bytes!), gif: false, from: s.name));
        } catch (e, st) {
          Logs().e('Sticker could not be added', e, st);
          failed++;
        }
        if (mounted) setState(() => _done = _done! + 1);
      }
      try {
        if (items.isNotEmpty) await account.store.addStickers(items);
      } catch (e, st) {
        Logs().e('Collection could not be saved', e, st);
        failed = chosen.length;
      }
    });
    if (failed > 0 && messenger.mounted) {
      messenger.showSnackBar(SnackBar(content: Text(tr('{0} stickers couldn\'t be added.', ['$failed']))));
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final all = _all, done = _done;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Stickers from WhatsApp')), actions: [
        if (all != null && all.isNotEmpty && done == null)
          IconButton(
              tooltip: tr('Choose another folder'), onPressed: _choose, icon: const Icon(Icons.folder_open_outlined)),
      ]),
      body: SafeArea(
          child: _loading
              ? const Center(child: Busy())
              : all == null || all.isEmpty
                  ? _empty(all == null)
                  : Column(children: [
                      if (done != null) LinearProgressIndicator(value: done / _chosen.length),
                      Expanded(
                          child: GridView.builder(
                              padding: const EdgeInsets.all(16),
                              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                                  maxCrossAxisExtent: 104, mainAxisSpacing: 8, crossAxisSpacing: 8),
                              itemCount: all.length,
                              itemBuilder: (_, i) => _Tile(all[i],
                                  key: ValueKey(all[i].uri),
                                  chosen: _chosen.contains(all[i]),
                                  onTap: done == null ? () => _toggle(all[i]) : null))),
                      Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                          child: SizedBox(
                              width: double.infinity,
                              child: FilledButton(
                                  onPressed: _chosen.isEmpty || done != null ? null : _add,
                                  child: Text(tr('Add {0}', ['${_chosen.length}']))))),
                    ])),
    );
  }

  Widget _empty(bool first) => Center(
      child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, spacing: 20, children: [
            Text(
                first
                    ? tr('Android opens the folder with your WhatsApp stickers. Confirm it there, then choose which ones you want in your collection.')
                    : tr('There are no new stickers in this folder.'),
                textAlign: TextAlign.center),
            FilledButton(onPressed: _choose, child: Text(first ? tr('Choose folder') : tr('Choose another folder'))),
          ])));
}

class _Tile extends StatefulWidget {
  const _Tile(this.sticker, {super.key, required this.chosen, required this.onTap});
  final DeviceSticker sticker;
  final bool chosen;
  final VoidCallback? onTap;
  @override
  State<_Tile> createState() => _TileState();
}

class _TileState extends State<_Tile> {
  late final Future<Uint8List?> _bytes = Device.instance.readSticker(widget.sticker);

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    const broken = Center(child: Icon(Icons.broken_image_outlined));
    return Semantics(
        button: true,
        selected: widget.chosen,
        label: tr('Sticker'),
        child: Material(
            color: widget.chosen ? s.primaryContainer : s.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(12),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
                onTap: widget.onTap,
                child: Stack(fit: StackFit.expand, children: [
                  Padding(
                      padding: const EdgeInsets.all(8),
                      child: FutureBuilder(
                          future: _bytes,
                          builder: (context, d) => switch (d.data) {
                                final b? => Image.memory(b,
                                    cacheWidth: (96 * MediaQuery.devicePixelRatioOf(context)).round(),
                                    fit: BoxFit.contain,
                                    gaplessPlayback: true,
                                    errorBuilder: (_, _, _) => broken),
                                null => d.connectionState == ConnectionState.done ? broken : const SizedBox(),
                              })),
                  if (widget.chosen)
                    Positioned(right: 4, bottom: 4, child: Icon(Icons.check_circle, size: 22, color: s.primary)),
                ]))));
  }
}
