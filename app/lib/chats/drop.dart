import 'package:matrix/matrix.dart' hide Device;
import 'package:material_ui/material_ui.dart';

import '../core/device.dart';
import '../core/files.dart';
import '../core/i18n.dart';
import '../core/outbox.dart';

/// Verschickt Dateien im Hintergrund, in ihrer Reihenfolge. [say] bekommt Hinweise zu allem, was nicht geklappt hat.
Future<void> sendFiles(Outbox outbox, Room room, List<LocalFile> files,
    {Event? inReplyTo, required void Function(String) say}) async {
  final sent = <Future<bool>>[];
  await outbox.during(() async {
    for (final f in files) {
      try {
        if ((await f.length() ?? 0) > uploadLimit) {
          say(tr('{0} is too large. The limit is 95 MB per file.', [f.name]));
          continue;
        }
        final file = MatrixFile.fromMimeType(bytes: await f.read(), name: f.name);
        final m = outbox.file(room, file,
            inReplyTo: sent.isEmpty ? inReplyTo : null, origin: await f.origin?.call(file.msgType));
        sent.add(m.sent);
        await m.shown;
      } catch (e, s) {
        Logs().e('File could not be read', e, s);
        say(tr('{0} couldn\'t be read.', [f.name]));
      }
    }
  });
  if ((await Future.wait(sent)).contains(false)) say(notAllSent);
}

/// Fragt nach, bevor abgelegte Dateien an [to] gehen. Losgelassen ist schnell einmal im falschen Chat.
Future<bool> confirmFiles(BuildContext context, List<LocalFile> files, String to) async =>
    await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
              title: Text(tr('Send to {0}', [to])),
              scrollable: true,
              content: files.length == 1 && files.single.picture
                  ? _Picture(files.single)
                  : Column(mainAxisSize: MainAxisSize.min, children: [for (final f in files) _Name(f)]),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
                TextButton(autofocus: true, onPressed: () => Navigator.pop(c, true), child: Text(tr('Send'))),
              ],
            )) ??
    false;

class _Name extends StatelessWidget {
  const _Name(this.file);
  final LocalFile file;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        Icon(file.picture ? Icons.image_outlined : Icons.description_outlined),
        const SizedBox(width: 12),
        Expanded(child: Text(file.name, maxLines: 2, overflow: TextOverflow.ellipsis)),
      ]));
}

/// Zeigt ein einzelnes Bild. Kann die App es nicht darstellen, steht dort sein Name.
class _Picture extends StatefulWidget {
  const _Picture(this.file);
  final LocalFile file;
  @override
  State<_Picture> createState() => _PictureState();
}

class _PictureState extends State<_Picture> {
  late final _bytes = () async {
    final f = widget.file;
    return (await f.length() ?? 0) > uploadLimit ? null : await f.read();
  }();

  @override
  Widget build(BuildContext context) => FutureBuilder(
      future: _bytes,
      builder: (_, d) => switch (d.data) {
            final b? => ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 400),
                child: Image.memory(b,
                    fit: BoxFit.contain, semanticLabel: widget.file.name, errorBuilder: (_, _, _) => _Name(widget.file))),
            null => _Name(widget.file),
          });
}

/// Nimmt im Browser Dateien an, die jemand auf [child] zieht, und zeigt währenddessen [label].
class DropArea extends StatefulWidget {
  const DropArea({super.key, required this.enabled, required this.label, required this.onDrop, required this.child});

  /// Wird bei jeder Bewegung gefragt, denn inzwischen kann etwas über [child] liegen.
  final bool Function() enabled;
  final String label;

  /// [folders] heißt: Es waren auch Ordner dabei. Sie fehlen in der Liste.
  final void Function(List<LocalFile> files, {required bool folders}) onDrop;
  final Widget child;
  @override
  State<DropArea> createState() => DropAreaState();
}

class DropAreaState extends State<DropArea> {
  bool _over = false;
  late final VoidCallback _stop;

  @override
  void initState() {
    super.initState();
    _stop = Device.instance.onDroppedFiles(over: over, out: out, take: take);
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  /// Dürfen Dateien an dieser Stelle des Fensters fallen?
  bool over(double x, double y) {
    final box = context.findRenderObject();
    final on = widget.enabled() && box is RenderBox && box.hasSize && box.size.contains(box.globalToLocal(Offset(x, y)));
    if (on != _over) setState(() => _over = on);
    return on;
  }

  void out() => _over ? setState(() => _over = false) : null;

  void take(List<LocalFile> files, {required bool folders}) => widget.onDrop(files, folders: folders);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context), s = t.colorScheme;
    return Stack(children: [
      Positioned.fill(child: widget.child),
      Positioned.fill(
          child: IgnorePointer(
              child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 120),
                  child: !_over
                      ? const SizedBox.shrink()
                      : Material(
                          color: s.surface.withValues(alpha: 0.9),
                          child: Container(
                              margin: const EdgeInsets.all(16),
                              padding: const EdgeInsets.all(24),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                  border: Border.all(color: s.primary, width: 2), borderRadius: BorderRadius.circular(26)),
                              child: Column(mainAxisSize: MainAxisSize.min, children: [
                                Icon(Icons.upload_file, size: 48, color: s.primary),
                                const SizedBox(height: 12),
                                Text(widget.label,
                                    textAlign: TextAlign.center,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: t.textTheme.titleMedium),
                              ])))))),
    ]);
  }
}
