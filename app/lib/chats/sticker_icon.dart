import 'package:material_ui/material_ui.dart';

/// Runder Sticker mit Gesicht, dessen Ecke sich ablöst. Das Symbol von Material sieht nach Notizzettel aus.
/// Größe und Farbe kommen wie bei [Icon] aus der Umgebung.
class StickerIcon extends StatelessWidget {
  const StickerIcon({super.key});
  @override
  Widget build(BuildContext context) {
    final i = IconTheme.of(context);
    final color = i.color ?? Theme.of(context).colorScheme.onSurface;
    return CustomPaint(
        size: Size.square(i.size ?? 24), painter: _StickerPainter(color.withValues(alpha: color.a * (i.opacity ?? 1))));
  }
}

class _StickerPainter extends CustomPainter {
  const _StickerPainter(this.color);
  final Color color;

  /// Rand, umgeschlagene Ecke und Mund auf 24 Einheiten.
  static final _lines = Path()
    ..moveTo(12, 21)
    ..arcToPoint(const Offset(21, 12), radius: const Radius.circular(9), largeArc: true)
    ..cubicTo(21, 12.8, 20.7, 13.4, 20.1, 14)
    ..lineTo(14, 20.1)
    ..cubicTo(13.4, 20.7, 12.8, 21, 12, 21)
    ..close()
    ..moveTo(12.6, 20.9)
    ..cubicTo(12, 16, 16, 12, 20.9, 12.6)
    ..moveTo(7.8, 13)
    ..cubicTo(8.3, 14.4, 9.3, 15.3, 10.7, 15.6);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    canvas.drawPath(
        _lines,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.9
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round);
    final eye = Paint()..color = color;
    canvas
      ..drawCircle(const Offset(8.8, 9.6), 1.25, eye)
      ..drawCircle(const Offset(14.4, 9.2), 1.25, eye);
  }

  @override
  bool shouldRepaint(_StickerPainter old) => old.color != color;
}
