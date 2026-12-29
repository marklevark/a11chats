import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import 'designs.dart';

/// Ob das Gerät Animationen reduzieren soll. Federn laufen sonst trotzdem in voller Länge.
bool get stillDevice => WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations;

/// Eine Feder als Kurve, für alles, was nur Kurven kennt. [seconds] reicht, bis sie ruht.
class SpringCurve extends Curve {
  SpringCurve(SpringDescription spring, this.seconds, {this.overshoot = true}) : _run = SpringSimulation(spring, 0, 1, 0);
  final double seconds;

  /// Ob die Feder über das Ziel hinausschwingt. Größen, die bis null gehen, dürfen das nicht.
  final bool overshoot;
  final SpringSimulation _run;

  @override
  double transformInternal(double t) {
    final x = _run.x(t * seconds);
    return overshoot ? x : x.clamp(0.0, 1.0);
  }
}

/// Dauer und Verlauf einer Bewegung.
class Motion {
  const Motion(this.time, this.curve);
  Motion._spring(SpringDescription spring, int ms, {bool overshoot = true})
      : this(Duration(milliseconds: ms), SpringCurve(spring, ms / 1000, overshoot: overshoot));

  final Duration time;
  final Curve curve;

  /// Kleines, das spürbar nachfedert.
  static final bouncy = Motion._spring(Springs.expressiveFastSpatial, 400);

  /// Größeres, das sanft nachfedert.
  static final smooth = Motion._spring(Springs.expressiveDefaultSpatial, 500);

  /// Federt an, schwingt aber nicht über.
  static final calm = Motion._spring(Springs.expressiveDefaultSpatial, 500, overshoot: false);

  /// Die Feder in Material 3 Expressive, sonst die Bewegung des Standard-Themes.
  static Motion of(BuildContext context, Motion spring, {required int ms, Curve curve = Curves.easeOutCubic}) =>
      DesignParts.of(context).expressive ? spring : Motion(Duration(milliseconds: ms), curve);
}

/// Fläche, deren Ecken und Farbe beim Ändern federnd ineinander übergehen.
class Morph extends ImplicitlyAnimatedWidget {
  Morph({super.key, required this.corners, required this.color, required this.child})
      : super(duration: Motion.bouncy.time, curve: Motion.bouncy.curve);
  final BorderRadius corners;
  final Color color;
  final Widget child;
  @override
  AnimatedWidgetBaseState<Morph> createState() => _MorphState();
}

class _MorphState extends AnimatedWidgetBaseState<Morph> {
  BorderRadiusTween? _corners;
  ColorTween? _color;

  @override
  void forEachTween(TweenVisitor<dynamic> visitor) {
    _corners = visitor(_corners, widget.corners, (v) => BorderRadiusTween(begin: v as BorderRadius)) as BorderRadiusTween?;
    _color = visitor(_color, widget.color, (v) => ColorTween(begin: v as Color)) as ColorTween?;
  }

  @override
  Widget build(BuildContext context) => Material(
      color: _color!.transform(animation.value.clamp(0, 1)),
      borderRadius: _corners!.evaluate(animation),
      animationDuration: Duration.zero,
      child: widget.child);
}

/// Lässt den Inhalt hereinfedern, sobald sich [page] ändert. Im Standard-Theme ist er sofort da.
class Entrance extends StatefulWidget {
  const Entrance({super.key, required this.page, required this.child});
  final int page;
  final Widget child;
  @override
  State<Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<Entrance> with SingleTickerProviderStateMixin {
  late final _shown = AnimationController(vsync: this, duration: Motion.smooth.time, value: 1);
  late final _scale = _shown.drive(Tween(begin: 0.94, end: 1.0).chain(CurveTween(curve: Motion.smooth.curve)));
  late final _fade = _shown.drive(CurveTween(curve: const Interval(0, 0.35)));

  @override
  void didUpdateWidget(Entrance old) {
    super.didUpdateWidget(old);
    if (old.page != widget.page && DesignParts.of(context).expressive && !stillDevice) _shown.forward(from: 0);
  }

  @override
  void dispose() {
    _shown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FadeTransition(opacity: _fade, child: ScaleTransition(scale: _scale, child: widget.child));
}
