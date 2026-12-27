import 'package:flutter/foundation.dart';
import 'package:matrix/matrix.dart' hide Device;
import 'package:material_ui/material_ui.dart';

import '../core/device.dart';
import '../core/files.dart';
import '../core/i18n.dart';
import '../core/link_draft.dart';
import '../core/mentions.dart';
import '../core/networks.dart';
import '../core/outbox.dart';
import '../core/share.dart';
import 'link_preview.dart';

/// Verschickt Geteiltes im Hintergrund an alle Chats. Liefert Hinweise zu allem, was nicht geklappt hat.
Future<List<String>> sendShared(Outbox outbox, List<SharedFile> files, String text, List<Room> rooms,
    {Future<LinkDraft?>? link}) async {
  final problems = <String>[];
  final sent = <Future<bool>>[];
  // Bei einem einzelnen Bild gehört der Text dazu, sonst ist er eine eigene Nachricht.
  bool caption(Room r) => text.isNotEmpty && files.length == 1 && r.canCaption(files.single.type, text.length);
  await outbox.during(() async {
    for (final f in files) {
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
      for (final r in rooms) {
        final m = outbox.file(r, file, extraContent: caption(r) ? {'body': text} : null);
        sent.add(m.sent);
        await m.shown;
      }
    }
    // Ohne die Datei fehlt dem Text der Zusammenhang.
    if (text.isEmpty || files.isNotEmpty && sent.isEmpty) return;
    for (final r in rooms) {
      if (caption(r)) continue;
      sent.add(link == null ? outbox.text(r, text).sent : outbox.message(r, textContent(r, text), link: link));
    }
  });
  if ((await Future.wait(sent)).contains(false)) {
    problems.add(tr('Not everything was sent. Long-press the failed message to send it again.'));
  }
  return problems;
}

/// Zeigt, was eine andere App geteilt hat, und schickt es nach einem Tipp ab. Die Seite schließt sich
/// dabei sofort und liefert true, verschickt wird im Hintergrund.
class SharePage extends StatefulWidget {
  const SharePage({super.key, required this.outbox, required this.shared, required this.rooms});
  final Outbox outbox;
  final Shared shared;
  final List<Room> rooms;
  @override
  State<SharePage> createState() => _SharePageState();
}

class _SharePageState extends State<SharePage> {
  late final _input = TextEditingController(text: widget.shared.text);
  late final _pictures = {for (final f in _files) f: Device.instance.sharedThumbnail(f)};

  bool _sent = false;

  /// Vorschau zum Link. Neben Dateien steht keine, dort ist der Text die Beschriftung.
  final _link = LinkWatcher();

  @override
  void initState() {
    super.initState();
    if (_files.isNotEmpty) return;
    _link.watch(_input.text);
    _input.addListener(() => setState(() => _link.watch(_input.text)));
  }

  List<SharedFile> get _files => widget.shared.files;

  @override
  void dispose() {
    _input.dispose();
    _link.dispose();
    super.dispose();
  }

  void _send() {
    final text = _input.text.trim();
    if (_sent || text.isEmpty && _files.isEmpty) return;
    _sent = true;
    final messenger = ScaffoldMessenger.of(context);
    sendShared(widget.outbox, _files, text, widget.rooms, link: _link.take()).then((problems) {
      if (problems.isNotEmpty && messenger.mounted) {
        messenger.showSnackBar(SnackBar(content: Text(problems.join('\n'))));
      }
    });
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final s = t.colorScheme;
    final alone = _files.isEmpty;
    final field = TextField(
        controller: _input,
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
            tooltip: tr('Send'), onPressed: _send, icon: const Icon(Icons.send_rounded)));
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
        LinkDraftCard(_link, margin: const EdgeInsets.symmetric(horizontal: 16)),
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
