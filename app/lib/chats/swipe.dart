import 'package:material_ui/material_ui.dart';
import 'package:flutter/gestures.dart' show DeviceGestureSettings, DragStartBehavior, kTouchSlop;

/// Wischgeste für eine Zeile in einer senkrecht scrollenden Liste.
///
/// [Dismissible] allein nimmt eine waagrechte Bewegung schon nach so wenigen
/// Pixeln an wie die Liste eine senkrechte, und es löst auch bei einem kurzen
/// Schnipsen aus, egal wie weit die Zeile gezogen wurde. Beim Scrollen
/// passiert das leicht aus Versehen. Hier muss der Finger sich erst deutlich
/// waagrecht bewegen, bevor die Zeile mitgeht, und [onSwipe] läuft nur, wenn
/// die Zeile beim Loslassen wirklich über [threshold] gezogen war.
class Swipe extends StatefulWidget {
  const Swipe({
    super.key,
    required this.child,
    required this.onSwipe,
    this.direction = DismissDirection.horizontal,
    this.threshold = 0.4,
    this.background,
    this.secondaryBackground,
  });

  final Widget child;
  final Future<void> Function(DismissDirection direction) onSwipe;
  final DismissDirection direction;

  /// Anteil der Zeilenbreite, über den gezogen werden muss.
  final double threshold;
  final Widget? background;
  final Widget? secondaryBackground;

  /// So viel mal weiter als die Liste zum Scrollen braucht die Geste, bis sie
  /// als waagrecht gilt.
  static const slopFactor = 3.0;

  @override
  State<Swipe> createState() => _SwipeState();
}

class _SwipeState extends State<Swipe> {
  double _progress = 0;
  double _released = 0;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final slop = (media.gestureSettings.touchSlop ?? kTouchSlop) * Swipe.slopFactor;
    // Gesten-Erkenner bekommen ihre Schwelle aus dem MediaQuery darüber: nur
    // das Wischen bekommt die größere, der Inhalt der Zeile wieder die normale.
    return Listener(
      onPointerDown: (_) => _released = 0,
      onPointerUp: (_) => _released = _progress,
      onPointerCancel: (_) => _released = 0,
      child: MediaQuery(
        data: media.copyWith(gestureSettings: DeviceGestureSettings(touchSlop: slop)),
        child: Dismissible(
          key: const ValueKey('swipe'),
          direction: widget.direction,
          // Die Zeile holt den Finger ein, sobald das Wischen erkannt ist.
          dragStartBehavior: DragStartBehavior.down,
          dismissThresholds: {
            DismissDirection.startToEnd: widget.threshold,
            DismissDirection.endToStart: widget.threshold,
          },
          background: widget.background,
          secondaryBackground: widget.secondaryBackground,
          onUpdate: (d) => _progress = d.progress,
          confirmDismiss: (d) async {
            if (_released >= widget.threshold) await widget.onSwipe(d);
            return false;
          },
          child: MediaQuery(data: media, child: widget.child),
        ),
      ),
    );
  }
}
