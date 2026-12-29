import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart' show Logs, MatrixImageFile;

import '../core/i18n.dart';
import '../parts.dart';

/// Was auf dem Bild liegt. Alle Angaben in Bildpunkten des unveränderten Bilds.
sealed class Mark {}

class Stroke extends Mark {
  Stroke(this.color, this.width, Offset start) : points = [start];
  final Color color;
  final double width;
  final List<Offset> points;
}

/// Text oder Emojis. [angle] gleicht aus, wie das Bild beim Schreiben gedreht war.
class Words extends Mark {
  Words(this.text, this.color, {required this.at, required this.size, required this.angle, required this.width});
  String text;
  Color color;
  Offset at;
  double size, angle;

  /// Breite, ab der umgebrochen wird, bei Schriftgröße 1.
  final double width;

  TextPainter _layout() => TextPainter(
      text: TextSpan(
          text: text,
          style: TextStyle(
              color: color,
              fontSize: size,
              height: 1.2,
              fontWeight: FontWeight.w600,
              // Hebt helle Schrift von hellem Grund ab und dunkle von dunklem.
              shadows: [
                Shadow(
                    color: color.computeLuminance() > 0.4 ? Colors.black54 : Colors.white54, blurRadius: size / 8),
              ])),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr)
    ..layout(maxWidth: width * size);

  void paint(Canvas canvas) {
    final t = _layout();
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(angle);
    t.paint(canvas, Offset(-t.width / 2, -t.height / 2));
    canvas.restore();
    t.dispose();
  }

  /// Liegt [p] auf dem Text? [slack] macht kleine Texte leichter zu treffen.
  bool hit(Offset p, double slack) {
    final t = _layout(), d = p - at;
    final c = math.cos(-angle), s = math.sin(-angle);
    final inside = (d.dx * c - d.dy * s).abs() <= t.width / 2 + slack && (d.dx * s + d.dy * c).abs() <= t.height / 2 + slack;
    t.dispose();
    return inside;
  }
}

/// Längste Seite beim Bearbeiten. Mehr verschicken die Netzwerke ohnehin nicht.
const _limit = 2560;

/// Entpackt ein Bild, höchstens so groß wie [limit].
Future<ui.Image> decodeLimited(Uint8List bytes, int limit) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  final codec = await ui.instantiateImageCodecWithSize(buffer, getTargetSize: (w, h) {
    final s = math.min(1.0, limit / math.max(w, h));
    return ui.TargetImageSize(width: math.max(1, (w * s).round()), height: math.max(1, (h * s).round()));
  });
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
}

Uint8List encodeJpeg(({ByteData pixels, int width, int height}) a) => img.encodeJpg(
    img.Image.fromBytes(width: a.width, height: a.height, bytes: a.pixels.buffer, numChannels: 4),
    quality: 90);

const markColors = [
  Color(0xFFE53935),
  Color(0xFFFFB300),
  Color(0xFF43A047),
  Color(0xFF1E88E5),
  Colors.white,
  Colors.black,
];

/// Was ein Finger auf dem Bild tut. Ohne Werkzeug verschiebt er Texte.
enum Tool { none, crop, draw }

/// Ein Bild und alles, was daran geändert wurde.
class PhotoEdit extends ChangeNotifier {
  /// [mirrored] heißt, dass [bytes] spiegelverkehrt sind.
  PhotoEdit(Uint8List bytes, {bool mirrored = false}) {
    ready = _open(bytes, mirrored);
  }
  late final Future<void> ready;
  ui.Image? image;
  bool failed = false, _closed = false;
  Rect crop = Rect.zero;
  int turns = 0;
  final marks = <Mark>[];

  Future<void> _open(Uint8List bytes, bool mirrored) async {
    try {
      var i = await decodeLimited(bytes, _limit);
      if (mirrored) i = await _flip(i);
      if (_closed) return i.dispose();
      image = i;
      crop = whole;
    } catch (e, s) {
      Logs().w('Image could not be opened', e, s);
      failed = true;
    }
    if (!_closed) notifyListeners();
  }

  static Future<ui.Image> _flip(ui.Image image) async {
    final recorder = ui.PictureRecorder();
    Canvas(recorder)
      ..translate(image.width.toDouble(), 0)
      ..scale(-1, 1)
      ..drawImage(image, Offset.zero, Paint());
    final picture = recorder.endRecording();
    try {
      return await picture.toImage(image.width, image.height);
    } finally {
      picture.dispose();
      image.dispose();
    }
  }

  Rect get whole => Rect.fromLTWH(0, 0, image!.width.toDouble(), image!.height.toDouble());

  void change(VoidCallback action) {
    action();
    notifyListeners();
  }

  void undo() => change(marks.removeLast);
  void rotate() => change(() => turns = (turns + 1) % 4);

  /// Das fertige Bild. Aufnahmeort, Gerät und andere Angaben der Kamera sind nicht mehr dabei.
  Future<MatrixImageFile> render() async {
    await ready;
    final flat = turns.isEven ? crop.size : crop.size.flipped;
    final size = Size(flat.width.roundToDouble(), flat.height.roundToDouble());
    final recorder = ui.PictureRecorder();
    // JPEG kennt keine Durchsicht, ohne Hintergrund würde sie schwarz.
    final canvas = Canvas(recorder)..drawColor(Colors.white, BlendMode.src);
    _paintImage(canvas, _View(size, crop, turns), image!, marks);
    final picture = recorder.endRecording();
    final out = await picture.toImage(size.width.toInt(), size.height.toInt());
    final pixels = await out.toByteData();
    picture.dispose();
    final (w, h) = (out.width, out.height);
    out.dispose();
    final bytes = await compute(encodeJpeg, (pixels: pixels!, width: w, height: h));
    return MatrixImageFile(bytes: bytes, name: 'photo.jpg', mimeType: 'image/jpeg', width: w, height: h);
  }

  @override
  void dispose() {
    _closed = true;
    image?.dispose();
    super.dispose();
  }
}

/// Knöpfe zum Bearbeiten für die obere Leiste.
List<Widget> editorTools(BuildContext context, PhotoEdit edit, Tool tool, Color color,
    {required bool enabled, required ValueChanged<Tool> onTool}) {
  final open = enabled && edit.image != null;
  Widget button(IconData icon, String label, VoidCallback? tap, {bool on = false}) => IconButton(
      tooltip: label,
      isSelected: on,
      color: Colors.white,
      disabledColor: Colors.white30,
      style: on ? IconButton.styleFrom(backgroundColor: Colors.white24) : null,
      onPressed: open ? tap : null,
      icon: Icon(icon));
  return [
    button(Icons.undo, tr('Undo'), edit.marks.isEmpty ? null : edit.undo),
    button(Icons.crop, tr('Crop'), () => onTool(Tool.crop), on: tool == Tool.crop),
    button(Icons.rotate_right, tr('Rotate'), edit.rotate),
    button(Icons.title, tr('Text'), () {
      onTool(Tool.none);
      addWords(context, edit, color);
    }),
    button(Icons.draw_outlined, tr('Draw'), () => onTool(Tool.draw), on: tool == Tool.draw),
  ];
}

/// Fragt nach einem Text und legt ihn mitten auf das Bild, oder ändert [old].
Future<void> addWords(BuildContext context, PhotoEdit edit, Color color, [Words? old]) async {
  final r = await showDialog<({String text, Color color})>(
      context: context,
      barrierColor: Colors.black87,
      builder: (_) => _WordsDialog(old?.text ?? '', old?.color ?? color));
  if (r == null || edit._closed) return;
  edit.change(() {
    if (old != null) {
      if (r.text.isEmpty) edit.marks.remove(old);
      old
        ..text = r.text
        ..color = r.color;
    } else if (r.text.isNotEmpty) {
      final wide = edit.turns.isEven ? edit.crop.width : edit.crop.height;
      edit.marks.add(Words(r.text, r.color,
          at: edit.crop.center, size: wide / 11, angle: -edit.turns * math.pi / 2, width: 10));
    }
  });
}

class _WordsDialog extends StatefulWidget {
  const _WordsDialog(this.text, this.color);
  final String text;
  final Color color;
  @override
  State<_WordsDialog> createState() => _WordsDialogState();
}

class _WordsDialogState extends State<_WordsDialog> {
  late final _input = TextEditingController(text: widget.text);
  late Color _color = widget.color;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _done() => Navigator.pop(context, (text: _input.text.trim(), color: _color));

  @override
  Widget build(BuildContext context) => Dialog.fullscreen(
      backgroundColor: Colors.transparent,
      child: SafeArea(
          child: Column(children: [
        Align(
            alignment: Alignment.centerRight,
            child: Padding(
                padding: const EdgeInsets.all(8),
                child: TextButton(
                    style: TextButton.styleFrom(foregroundColor: Colors.white),
                    onPressed: _done,
                    child: Text(tr('Done'))))),
        Expanded(
            child: Center(
                child: TextField(
                    controller: _input,
                    autofocus: true,
                    minLines: 1,
                    maxLines: null,
                    textAlign: TextAlign.center,
                    textCapitalization: TextCapitalization.sentences,
                    cursorColor: Colors.white,
                    style: TextStyle(
                        color: _color,
                        fontSize: 32,
                        height: 1.2,
                        fontWeight: FontWeight.w600,
                        // Schwarz ist auf dem dunklen Grund sonst nicht zu sehen.
                        shadows: _color == Colors.black ? const [Shadow(color: Colors.white, blurRadius: 4)] : null),
                    decoration: InputDecoration(
                        hintText: tr('Text or emoji'),
                        hintStyle: const TextStyle(color: Colors.white54),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.all(20))))),
        Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: SizedBox(height: 64, child: ColorRow(_color, (c) => setState(() => _color = c)))),
      ])));
}

class ColorRow extends StatelessWidget {
  const ColorRow(this.color, this.onPick, {super.key});
  final Color color;
  final ValueChanged<Color> onPick;
  @override
  Widget build(BuildContext context) => Row(children: [
        for (final (i, c) in markColors.indexed)
          Expanded(
              child: Semantics(
                  button: true,
                  selected: c == color,
                  label: tr('Color {0}', [i + 1]),
                  child: InkResponse(
                      onTap: () => onPick(c),
                      child: Center(
                          child: Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                  color: c,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                      color: c == color ? Colors.white : Colors.white30,
                                      width: c == color ? 4 : 1))))))),
      ]);
}

/// Das Bild zum Bearbeiten, so groß wie der Platz es zulässt.
class PhotoCanvas extends StatefulWidget {
  const PhotoCanvas(this.edit, {super.key, required this.tool, required this.color, this.enabled = true});
  final PhotoEdit edit;
  final Tool tool;
  final Color color;
  final bool enabled;
  @override
  State<PhotoCanvas> createState() => _PhotoCanvasState();
}

class _PhotoCanvasState extends State<PhotoCanvas> {
  PhotoEdit get _edit => widget.edit;
  bool get _cropping => widget.tool == Tool.crop;

  /// Welche Ecke gezogen wird, null verschiebt den ganzen Ausschnitt.
  Alignment? _corner;

  /// Text unter dem Finger, mit Größe und Drehung zu Beginn.
  ({Words words, double size, double angle})? _held;
  Stroke? _stroke;

  /// Wo der erste Finger aufkam. Bis die Bewegung erkannt ist, ist er schon ein Stück weiter.
  Offset _down = Offset.zero, _last = Offset.zero;
  int _fingers = 0;

  /// Beim Zuschneiden ist das ganze Bild zu sehen, sonst nur der Ausschnitt.
  _View _view(Size size) => _View(size, _cropping ? _edit.whole : _edit.crop, _edit.turns);

  Words? _wordsAt(Offset p, double scale) =>
      _edit.marks.whereType<Words>().where((w) => w.hit(p, 12 / scale)).lastOrNull;

  void _start(Offset at, Size size) {
    final v = _view(size);
    final p = v.toImage(at);
    _stroke = null;
    _last = at;
    switch (widget.tool) {
      case Tool.none:
        // Kommt ein zweiter Finger dazu, bleibt es beim selben Text.
        final again = _held != null;
        final w = _held?.words ?? _wordsAt(v.toImage(_down), v.scale);
        if (w == null) return;
        _held = (words: w, size: w.size, angle: w.angle);
        if (!again) _edit.change(() => w.at += p - v.toImage(_down));
      case Tool.draw:
        _edit.change(() => _edit.marks.add(_stroke = Stroke(widget.color, 5 / v.scale, p)));
      case Tool.crop:
        _corner = null;
        var nearest = 36 / v.scale;
        for (final a in const [Alignment.topLeft, Alignment.topRight, Alignment.bottomLeft, Alignment.bottomRight]) {
          final d = (a.withinRect(_edit.crop) - p).distance;
          if (d >= nearest) continue;
          nearest = d;
          _corner = a;
        }
    }
  }

  void _move(ScaleUpdateDetails d, Size size) {
    final v = _view(size);
    final p = v.toImage(d.localFocalPoint), delta = p - v.toImage(_last);
    // focalPointDelta zählt den Weg bis zum Erkennen der Geste mit.
    _last = d.localFocalPoint;
    switch (widget.tool) {
      case Tool.none:
        final h = _held;
        if (h == null) return;
        _edit.change(() => h.words
          ..at += delta
          ..size = (h.size * d.scale).clamp(12 / v.scale, 400 / v.scale)
          ..angle = h.angle + d.rotation);
      case Tool.draw:
        // Ein zweiter Finger soll keinen Strich quer über das Bild ziehen.
        if (d.pointerCount == 1) _edit.change(() => _stroke?.points.add(p));
      case Tool.crop:
        _edit.change(() => _moveCrop(p, delta));
    }
  }

  void _moveCrop(Offset p, Offset delta) {
    final all = _edit.whole, corner = _corner, crop = _edit.crop;
    if (corner == null) {
      _edit.crop = crop.shift(Offset(delta.dx.clamp(all.left - crop.left, all.right - crop.right),
          delta.dy.clamp(all.top - crop.top, all.bottom - crop.bottom)));
      return;
    }
    final min = math.min(48.0, all.shortestSide);
    final fixed = Alignment(-corner.x, -corner.y).withinRect(crop);
    _edit.crop = Rect.fromPoints(
        fixed,
        Offset(
            corner.x < 0 ? p.dx.clamp(all.left, math.max(all.left, fixed.dx - min)) : p.dx.clamp(math.min(all.right, fixed.dx + min), all.right),
            corner.y < 0 ? p.dy.clamp(all.top, math.max(all.top, fixed.dy - min)) : p.dy.clamp(math.min(all.bottom, fixed.dy + min), all.bottom)));
  }

  void _tap(Offset at, Size size) {
    final v = _view(size);
    if (_wordsAt(v.toImage(at), v.scale) case final w?) addWords(context, _edit, w.color, w);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: _edit,
      builder: (context, _) {
        final image = _edit.image;
        if (image == null) {
          return Center(
              child: _edit.failed
                  ? Text(tr('The image couldn\'t be used.'), style: const TextStyle(color: Colors.white))
                  : const Busy());
        }
        return LayoutBuilder(builder: (_, box) {
          final size = box.biggest, on = widget.enabled;
          return Listener(
              onPointerDown: (e) {
                if (_fingers++ > 0) return;
                _down = e.localPosition;
                _held = null;
              },
              onPointerUp: (_) => _fingers--,
              onPointerCancel: (_) => _fingers--,
              child: GestureDetector(
                  onScaleStart: on ? (d) => _start(d.localFocalPoint, size) : null,
                  onScaleUpdate: on ? (d) => _move(d, size) : null,
                  onTapUp: on && widget.tool == Tool.none ? (d) => _tap(d.localPosition, size) : null,
                  child: Semantics(
                      image: true,
                      label: tr('Photo'),
                      child: CustomPaint(
                          size: size,
                          painter: _EditorPainter(_view(size), image, _edit.marks, _cropping ? _edit.crop : null)))));
        });
      });
}

/// Kleine Ansicht des bearbeiteten Bilds, auf ein Quadrat beschnitten.
class PhotoThumb extends StatelessWidget {
  const PhotoThumb(this.edit, {super.key});
  final PhotoEdit edit;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: edit,
      builder: (_, _) {
        final image = edit.image;
        if (image == null) return const SizedBox();
        final size = edit.turns.isEven ? edit.crop.size : edit.crop.size.flipped;
        return FittedBox(
            fit: BoxFit.cover,
            clipBehavior: Clip.hardEdge,
            child: CustomPaint(size: size, painter: _EditorPainter(_View(size, edit.crop, edit.turns), image, edit.marks, null)));
      });
}

/// Bearbeitet ein Bild aus dem Chat. Liefert das fertige Bild, sobald auf Senden getippt wird.
class ImageEditor extends StatefulWidget {
  const ImageEditor({super.key, required this.bytes});
  final Uint8List bytes;
  @override
  State<ImageEditor> createState() => _ImageEditorState();
}

class _ImageEditorState extends State<ImageEditor> {
  late final _edit = PhotoEdit(widget.bytes);
  Tool _tool = Tool.draw;
  Color _color = markColors.first;
  bool _busy = false;

  @override
  void dispose() {
    _edit.dispose();
    super.dispose();
  }

  Future<void> _done() async {
    setState(() => _busy = true);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final file = await _edit.render();
      if (mounted) navigator.pop(file);
    } catch (e, s) {
      Logs().e('Image could not be edited', e, s);
      messenger.showSnackBar(SnackBar(content: Text(tr('The image couldn\'t be used.'))));
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: _edit,
      builder: (context, _) => Scaffold(
            backgroundColor: Colors.black,
            appBar: AppBar(
                backgroundColor: Colors.black,
                foregroundColor: Colors.white,
                leading: IconButton(
                    tooltip: tr('Cancel'), onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
                actions: editorTools(context, _edit, _tool, _color,
                    enabled: !_busy, onTool: (t) => setState(() => _tool = t))),
            body: SafeArea(
                child: Column(children: [
              Expanded(
                  child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: PhotoCanvas(_edit, tool: _tool, color: _color, enabled: !_busy))),
              SizedBox(
                  height: 72,
                  child: Row(children: [
                    const SizedBox(width: 12),
                    Expanded(
                        child: _tool == Tool.draw
                            ? ColorRow(_color, (c) => setState(() => _color = c))
                            : const SizedBox()),
                    const SizedBox(width: 12),
                    SizedBox.square(
                        dimension: 52,
                        child: IconButton.filled(
                            tooltip: tr('Send'),
                            onPressed: _edit.image == null || _busy ? null : _done,
                            icon: _busy
                                ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                                : const Icon(Icons.send_rounded))),
                    const SizedBox(width: 12),
                  ])),
            ])),
          ));
}

/// Rechnet zwischen Bildschirm und Bild um: [part] des Bilds, um
/// Vierteldrehungen gedreht, mittig und so groß wie möglich in [size].
class _View {
  _View(this.size, this.part, this.turns)
      : scale = math.min(size.width / (turns.isEven ? part.width : part.height),
            size.height / (turns.isEven ? part.height : part.width));
  final Size size;
  final Rect part;
  final int turns;
  final double scale;

  Offset toImage(Offset p) {
    final q = p - size.center(Offset.zero);
    final back = switch (turns) {
      1 => Offset(q.dy, -q.dx),
      2 => -q,
      3 => Offset(-q.dy, q.dx),
      _ => q,
    };
    return back / scale + part.center;
  }

  void apply(Canvas canvas) => canvas
    ..translate(size.width / 2, size.height / 2)
    ..rotate(turns * math.pi / 2)
    ..scale(scale)
    ..translate(-part.center.dx, -part.center.dy);
}

void _paintImage(Canvas canvas, _View view, ui.Image image, List<Mark> marks) {
  canvas.save();
  view.apply(canvas);
  canvas
    ..clipRect(view.part)
    ..drawImage(image, Offset.zero, Paint()..filterQuality = FilterQuality.medium);
  for (final m in marks) {
    switch (m) {
      case Words():
        m.paint(canvas);
      case Stroke(:final points):
        canvas.drawPath(
            Path()..addPolygon(points.length == 1 ? [points.first, points.first + const Offset(0.1, 0)] : points, false),
            Paint()
              ..color = m.color
              ..strokeWidth = m.width
              ..strokeCap = StrokeCap.round
              ..strokeJoin = StrokeJoin.round
              ..style = PaintingStyle.stroke);
    }
  }
  canvas.restore();
}

class _EditorPainter extends CustomPainter {
  const _EditorPainter(this.view, this.image, this.marks, this.crop);
  final _View view;
  final ui.Image image;
  final List<Mark> marks;
  final Rect? crop;

  @override
  void paint(Canvas canvas, Size size) {
    _paintImage(canvas, view, image, marks);
    final c = crop;
    if (c == null) return;
    canvas.save();
    view.apply(canvas);
    canvas
      ..drawPath(
          Path()
            ..fillType = PathFillType.evenOdd
            ..addRect(view.part)
            ..addRect(c),
          Paint()..color = const Color(0x99000000))
      ..drawRect(
          c,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2 / view.scale);
    for (final p in [c.topLeft, c.topRight, c.bottomLeft, c.bottomRight]) {
      canvas.drawCircle(p, 9 / view.scale, Paint()..color = Colors.white);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_EditorPainter old) => true;
}
