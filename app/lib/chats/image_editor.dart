import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart' show Logs, MatrixImageFile;

import '../core/i18n.dart';
import '../parts.dart';

/// Ein gezeichneter Strich, in Bildpunkten des unveränderten Bilds.
typedef Stroke = ({Color color, double width, List<Offset> points});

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

/// Zuschneiden, Drehen und Zeichnen. Liefert das fertige Bild, sobald auf Senden getippt wird.
class ImageEditor extends StatefulWidget {
  const ImageEditor({super.key, required this.bytes});
  final Uint8List bytes;
  @override
  State<ImageEditor> createState() => _ImageEditorState();
}

class _ImageEditorState extends State<ImageEditor> {
  static const _colors = [
    Color(0xFFE53935),
    Color(0xFFFFB300),
    Color(0xFF43A047),
    Color(0xFF1E88E5),
    Colors.white,
    Colors.black,
  ];
  ui.Image? _image;
  bool _failed = false, _cropping = false, _busy = false;
  Color _color = _colors.first;
  Rect _crop = Rect.zero;
  int _turns = 0;
  final _strokes = <Stroke>[];

  /// Welche Ecke gezogen wird, null verschiebt den ganzen Ausschnitt.
  Alignment? _corner;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    try {
      final i = await decodeLimited(widget.bytes, _limit);
      if (!mounted) return i.dispose();
      setState(() {
        _image = i;
        _crop = _whole(i);
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  static Rect _whole(ui.Image i) => Rect.fromLTWH(0, 0, i.width.toDouble(), i.height.toDouble());

  /// Beim Zuschneiden ist das ganze Bild zu sehen, sonst nur der Ausschnitt.
  _View _view(Size size) => _View(size, _cropping ? _whole(_image!) : _crop, _turns);

  void _start(Offset at, Size size) {
    final v = _view(size);
    final p = v.toImage(at);
    if (!_cropping) {
      setState(() => _strokes.add((color: _color, width: 5 / v.scale, points: [p])));
      return;
    }
    _corner = null;
    var nearest = 36 / v.scale;
    for (final a in const [Alignment.topLeft, Alignment.topRight, Alignment.bottomLeft, Alignment.bottomRight]) {
      final d = (a.withinRect(_crop) - p).distance;
      if (d >= nearest) continue;
      nearest = d;
      _corner = a;
    }
  }

  void _move(Offset at, Offset delta, Size size) {
    final v = _view(size);
    final p = v.toImage(at);
    if (!_cropping) return setState(() => _strokes.last.points.add(p));
    final all = _whole(_image!);
    final corner = _corner;
    setState(() {
      if (corner == null) {
        final d = p - v.toImage(at - delta);
        _crop = _crop.shift(Offset(d.dx.clamp(all.left - _crop.left, all.right - _crop.right),
            d.dy.clamp(all.top - _crop.top, all.bottom - _crop.bottom)));
        return;
      }
      final min = math.min(48.0, all.shortestSide);
      final fixed = Alignment(-corner.x, -corner.y).withinRect(_crop);
      _crop = Rect.fromPoints(
          fixed,
          Offset(
              corner.x < 0 ? p.dx.clamp(all.left, math.max(all.left, fixed.dx - min)) : p.dx.clamp(math.min(all.right, fixed.dx + min), all.right),
              corner.y < 0 ? p.dy.clamp(all.top, math.max(all.top, fixed.dy - min)) : p.dy.clamp(math.min(all.bottom, fixed.dy + min), all.bottom)));
    });
  }

  Future<void> _done() async {
    setState(() => _busy = true);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final flat = _turns.isEven ? _crop.size : _crop.size.flipped;
      final size = Size(flat.width.roundToDouble(), flat.height.roundToDouble());
      final recorder = ui.PictureRecorder();
      // JPEG kennt keine Durchsicht, ohne Hintergrund würde sie schwarz.
      final canvas = Canvas(recorder)..drawColor(Colors.white, BlendMode.src);
      _paintImage(canvas, _View(size, _crop, _turns), _image!, _strokes);
      final picture = recorder.endRecording();
      final out = await picture.toImage(size.width.toInt(), size.height.toInt());
      final pixels = await out.toByteData();
      picture.dispose();
      final (w, h) = (out.width, out.height);
      out.dispose();
      final bytes = await compute(encodeJpeg, (pixels: pixels!, width: w, height: h));
      navigator.pop(MatrixImageFile(bytes: bytes, name: 'photo.jpg', mimeType: 'image/jpeg', width: w, height: h));
    } catch (e, s) {
      Logs().e('Image could not be edited', e, s);
      messenger.showSnackBar(SnackBar(content: Text(tr('The image couldn\'t be used.'))));
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final image = _image;
    Widget tool(IconData icon, String label, VoidCallback? tap, {bool on = false}) => IconButton(
        tooltip: label,
        isSelected: on,
        color: Colors.white,
        disabledColor: Colors.white30,
        style: on ? IconButton.styleFrom(backgroundColor: Colors.white24) : null,
        onPressed: _busy ? null : tap,
        icon: Icon(icon));
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          leading: IconButton(
              tooltip: tr('Cancel'), onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
          actions: [
            tool(Icons.undo, tr('Undo'), _strokes.isEmpty ? null : () => setState(_strokes.removeLast)),
            tool(Icons.crop, tr('Crop'), image == null ? null : () => setState(() => _cropping = true), on: _cropping),
            tool(Icons.rotate_right, tr('Rotate'),
                image == null ? null : () => setState(() => _turns = (_turns + 1) % 4)),
            tool(Icons.draw_outlined, tr('Draw'), image == null ? null : () => setState(() => _cropping = false),
                on: !_cropping),
          ]),
      body: SafeArea(
          child: Column(children: [
        Expanded(
            child: image == null
                ? Center(
                    child: _failed
                        ? Text(tr('The image couldn\'t be used.'), style: const TextStyle(color: Colors.white))
                        : const Busy())
                : Padding(
                    padding: const EdgeInsets.all(16),
                    child: LayoutBuilder(
                        builder: (_, box) => GestureDetector(
                            onPanStart: _busy ? null : (d) => _start(d.localPosition, box.biggest),
                            onPanUpdate: _busy ? null : (d) => _move(d.localPosition, d.delta, box.biggest),
                            child: Semantics(
                                image: true,
                                label: tr('Photo'),
                                child: CustomPaint(
                                    size: box.biggest,
                                    painter: _EditorPainter(
                                        _view(box.biggest), image, _strokes, _cropping ? _crop : null))))))),
        SizedBox(
            height: 72,
            child: Row(children: [
              const SizedBox(width: 12),
              if (!_cropping)
                for (final (i, c) in _colors.indexed)
                  Expanded(
                      child: Semantics(
                          button: true,
                          selected: c == _color,
                          label: tr('Color {0}', [i + 1]),
                          child: InkResponse(
                              onTap: () => setState(() => _color = c),
                              child: Center(
                                  child: Container(
                                      width: 30,
                                      height: 30,
                                      decoration: BoxDecoration(
                                          color: c,
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                              color: c == _color ? Colors.white : Colors.white30,
                                              width: c == _color ? 4 : 1)))))))
              else
                const Spacer(),
              const SizedBox(width: 12),
              SizedBox.square(
                  dimension: 52,
                  child: IconButton.filled(
                      tooltip: tr('Send'),
                      onPressed: image == null || _busy ? null : _done,
                      icon: _busy
                          ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.send_rounded))),
              const SizedBox(width: 12),
            ])),
      ])),
    );
  }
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

void _paintImage(Canvas canvas, _View view, ui.Image image, List<Stroke> strokes) {
  canvas.save();
  view.apply(canvas);
  canvas
    ..clipRect(view.part)
    ..drawImage(image, Offset.zero, Paint()..filterQuality = FilterQuality.medium);
  for (final s in strokes) {
    final p = Paint()
      ..color = s.color
      ..strokeWidth = s.width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    canvas.drawPath(
        Path()..addPolygon(s.points.length == 1 ? [s.points.first, s.points.first + const Offset(0.1, 0)] : s.points, false),
        p);
  }
  canvas.restore();
}

class _EditorPainter extends CustomPainter {
  const _EditorPainter(this.view, this.image, this.strokes, this.crop);
  final _View view;
  final ui.Image image;
  final List<Stroke> strokes;
  final Rect? crop;

  @override
  void paint(Canvas canvas, Size size) {
    _paintImage(canvas, view, image, strokes);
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
