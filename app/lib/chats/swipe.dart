import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../motion.dart';
import '../parts.dart';

/// Wischgeste für eine Zeile in einer senkrecht scrollenden Liste.
///
/// [Dismissible] nimmt eine waagrechte Bewegung schon nach so wenigen Pixeln
/// an wie die Liste eine senkrechte, und es löst auch bei einem kurzen
/// Schnipsen aus, egal wie weit die Zeile gezogen wurde. Beim Scrollen
/// passiert das leicht aus Versehen. Hier muss der Finger sich erst deutlich
/// waagrecht bewegen, bevor die Zeile mitgeht, und [onSwipe] läuft nur, wenn
/// die Zeile beim Loslassen wirklich über [threshold] gezogen war. Danach
/// gleitet sie zurück.
///
/// Die größere Schwelle bekommt nur der eigene Gesten-Erkenner. Die Zeile
/// hängt so nicht am ganzen MediaQuery und baut sich nicht in jedem Bild neu
/// auf, während die Tastatur aufgeht.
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

  /// Hinter der Zeile beim Wischen zum Zeilenende, [secondaryBackground] zum
  /// Zeilenanfang. Fehlt dieser, gilt [background] für beide Richtungen.
  final Widget? background;
  final Widget? secondaryBackground;

  /// So viel mal weiter als die Liste zum Scrollen braucht die Geste, bis sie
  /// als waagrecht gilt.
  static const slopFactor = 3.0;

  @override
  State<Swipe> createState() => _SwipeState();
}

class _SwipeState extends State<Swipe> with SingleTickerProviderStateMixin {
  /// Weg als Anteil der Breite, zum Zeilenende positiv, zum Anfang negativ.
  late final _offset = AnimationController(vsync: this, lowerBound: -1, upperBound: 1, value: 0);
  late final _slide = _offset.drive(Tween(begin: Offset.zero, end: const Offset(1, 0)));
  double _width = 1;
  bool _springs = false;

  /// Zu welcher Seite gezogen war, während die Zeile zurückfedert. Schwingt sie
  /// über, soll nicht kurz der Hintergrund der anderen Seite aufblitzen.
  double _side = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _springs = DesignParts.of(context).expressive;
  }

  @override
  void dispose() {
    _offset.dispose();
    super.dispose();
  }

  bool _allows(DismissDirection d) => widget.direction == DismissDirection.horizontal || widget.direction == d;

  void _start(DragStartDetails _) {
    _offset.stop();
    _side = 0;
    _width = math.max(1, context.size?.width ?? 1);
  }

  void _update(DragUpdateDetails d) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final v = (_offset.value + (rtl ? -1 : 1) * d.primaryDelta! / _width).clamp(-1.0, 1.0);
    final allowed = v > 0 ? _allows(DismissDirection.startToEnd) : v >= 0 || _allows(DismissDirection.endToStart);
    _offset.value = allowed ? v : 0;
  }

  void _end(DragEndDetails d) {
    final v = _offset.value;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    _back((rtl ? -1 : 1) * (d.primaryVelocity ?? 0) / _width);
    if (v.abs() >= widget.threshold) {
      unawaited(widget.onSwipe(v > 0 ? DismissDirection.startToEnd : DismissDirection.endToStart));
    }
  }

  /// [velocity] in Zeilenbreiten pro Sekunde. Die Feder nimmt den Schwung des Fingers mit.
  void _back([double velocity = 0]) {
    if (!_springs || stillDevice) {
      _offset.animateTo(0, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      return;
    }
    _side = _offset.value.sign;
    _offset.animateWith(
        SpringSimulation(Springs.expressiveFastSpatial, _offset.value, 0, velocity.clamp(-4, 4), snapToEnd: true));
  }

  @override
  Widget build(BuildContext context) {
    if (widget.direction == DismissDirection.none) return widget.child;
    final slop = (MediaQuery.maybeGestureSettingsOf(context)?.touchSlop ?? kTouchSlop) * Swipe.slopFactor;
    return RawGestureDetector(
      gestures: {
        HorizontalDragGestureRecognizer: GestureRecognizerFactoryWithHandlers<HorizontalDragGestureRecognizer>(
          () => HorizontalDragGestureRecognizer(debugOwner: this),
          (r) => r
            ..gestureSettings = DeviceGestureSettings(touchSlop: slop)
            ..onStart = _start
            ..onUpdate = _update
            ..onEnd = _end
            ..onCancel = () => _back(),
        ),
      },
      // Die Zeile bekommt dieselben Vorgaben wie ohne Wischen.
      child: Stack(fit: StackFit.passthrough, children: [
        AnimatedBuilder(
            animation: _offset,
            builder: (_, _) => switch (_offset.value) {
                  > 0 when _side >= 0 => Positioned.fill(child: widget.background ?? const SizedBox()),
                  < 0 when _side <= 0 => Positioned.fill(child: widget.secondaryBackground ?? widget.background ?? const SizedBox()),
                  _ => const SizedBox.shrink(),
                }),
        SlideTransition(position: _slide, textDirection: Directionality.of(context), child: widget.child),
      ]),
    );
  }
}
