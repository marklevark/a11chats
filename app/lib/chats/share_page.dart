import 'package:flutter/foundation.dart';
import 'package:matrix/matrix.dart' hide Device;
import 'package:material_ui/material_ui.dart';

import '../core/device.dart';
import '../core/files.dart';
import '../core/i18n.dart';
import '../core/networks.dart';
import '../core/share.dart';

/// Zeigt, was eine andere App geteilt hat, und schickt es nach einem Tipp ab. Liefert true, sobald es unterwegs ist.
class SharePage extends StatefulWidget {
  const SharePage({super.key, required this.shared, required this.rooms});
  final Shared shared;
  final List<Room> rooms;
  @override
  State<SharePage> createState() => _SharePageState();
}

class _SharePageState extends State<SharePage> {
  late final _input = TextEditingController(text: widget.shared.text);
  late final _pictures = {for (final f in _files) f: Device.instance.sharedThumbnail(f)};

  /// Nummer der Datei, die gerade verschickt wird.
  int? _sending;

  List<SharedFile> get _files => widget.shared.files;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<bool> _try(Future<Object?> Function() action) async {
    try {
      return await action() != null;
    } catch (e, s) {
      Logs().e('Sharing failed', e, s);
      return false;
    }
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (_sending != null || text.isEmpty && _files.isEmpty) return;
    final messenger = ScaffoldMessenger.of(context);
    final problems = <String>[];
    var tried = 0, failed = 0;
    // Bei einem einzelnen Bild gehört der Text dazu, sonst ist er eine eigene Nachricht.
    bool caption(Room r) => text.isNotEmpty && _files.length == 1 && r.canCaption(_files.single.type, text.length);
    for (final (i, f) in _files.indexed) {
      if (mounted) setState(() => _sending = i);
      final Uint8List bytes;
      try {
        final path = await Device.instance.copyShared(f, uploadLimit);
        if (path == null) {
          problems.add(tr('{0} is too large. The limit is 95 MB per file.', [f.name]));
          continue;
        }
        bytes = await takeFile(path);
      } catch (e, s) {
        Logs().e('Shared file could not be read', e, s);
        problems.add(tr('{0} couldn\'t be read.', [f.name]));
        continue;
      }
      final file = MatrixFile.fromMimeType(bytes: bytes, name: f.name, mimeType: f.mime);
      for (final r in widget.rooms) {
        tried++;
        if (!await _try(() => r.sendFileEvent(file, extraContent: caption(r) ? {'body': text} : null))) failed++;
      }
    }
    // Ohne die Datei fehlt dem Text der Zusammenhang.
    if (text.isNotEmpty && (_files.isEmpty || tried > 0)) {
      if (mounted) setState(() => _sending = _files.length);
      for (final r in widget.rooms) {
        if (caption(r)) continue;
        tried++;
        if (!await _try(() => r.sendTextEvent(text, parseCommands: false))) failed++;
      }
    }
    if (failed > 0) problems.add(tr('Not everything was sent. Long-press the failed message to send it again.'));
    if (problems.isNotEmpty) messenger.showSnackBar(SnackBar(content: Text(problems.join('\n'))));
    if (!mounted) return;
    tried > 0 ? Navigator.pop(context, true) : setState(() => _sending = null);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final s = t.colorScheme;
    final sending = _sending;
    final alone = _files.isEmpty;
    final field = TextField(
        controller: _input,
        enabled: sending == null,
        expands: alone,
        minLines: alone ? null : 1,
        maxLines: alone ? null : 5,
        textAlignVertical: TextAlignVertical.top,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
            hintText: alone ? tr('Message') : tr('Add a message'),
            filled: !alone,
            fillColor: s.surfaceContainerHigh,
            contentPadding: alone ? null : const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            border: alone ? InputBorder.none : OutlineInputBorder(borderRadius: BorderRadius.circular(26), borderSide: BorderSide.none)));
    final send = SizedBox.square(
        dimension: 52,
        child: IconButton.filled(
            tooltip: tr('Send'), onPressed: sending == null ? _send : null, icon: const Icon(Icons.send_rounded)));
    return Scaffold(
      appBar: AppBar(
          titleSpacing: 0,
          title: Text(tr('Send to {0}', [shareNames(widget.rooms).join(', ')]), maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: SafeArea(
          child: Column(children: [
        Expanded(
            child: alone
                ? Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: field)
                : _files.length == 1
                    ? Padding(padding: const EdgeInsets.all(16), child: Center(child: _tile(_files.single, BoxFit.contain)))
                    : GridView.extent(
                        maxCrossAxisExtent: 180,
                        padding: const EdgeInsets.all(16),
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                        children: [for (final f in _files) _tile(f, BoxFit.cover)])),
        if (sending != null) ...[
          const LinearProgressIndicator(minHeight: 3),
          Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Semantics(
                  liveRegion: true,
                  child: Text(sending < _files.length && _files.length > 1
                      ? tr('Sending {0} of {1} …', [sending + 1, _files.length])
                      : tr('Sending …')))),
        ],
        Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(child: alone ? const SizedBox() : field),
              const SizedBox(width: 6),
              send,
            ])),
      ])),
    );
  }

  Widget _tile(SharedFile f, BoxFit fit) {
    final s = Theme.of(context).colorScheme;
    final video = f.type == MessageTypes.Video;
    return Semantics(
        label: f.name,
        excludeSemantics: true,
        child: FutureBuilder(
            future: _pictures[f],
            builder: (_, d) => ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: switch (d.data) {
                  final p? => Stack(fit: StackFit.passthrough, children: [
                      Image.memory(p, fit: fit),
                      if (video) const Positioned.fill(child: Icon(Icons.play_circle, size: 48, color: Colors.white)),
                    ]),
                  null => ColoredBox(
                      color: s.surfaceContainerHigh,
                      child: Center(
                          child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(mainAxisSize: MainAxisSize.min, children: [
                                Icon(
                                    switch (f.type) {
                                      MessageTypes.Image => Icons.image_outlined,
                                      MessageTypes.Video => Icons.movie_outlined,
                                      MessageTypes.Audio => Icons.audiotrack_outlined,
                                      _ => Icons.description_outlined,
                                    },
                                    size: 36,
                                    color: s.onSurfaceVariant),
                                const SizedBox(height: 8),
                                Text(f.name, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center),
                              ])))),
                })));
  }
}
