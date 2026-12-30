import 'package:flutter/gestures.dart' show Drag;
import 'package:material_ui/material_ui.dart';

/// Zeigt ein Menü, das von unten hochkommt. Es schließt sich beim Herunterstreichen, auch wenn der
/// Finger auf einer Liste liegt. Sonst würde die Liste die Geste für sich behalten.
Future<T?> showSheet<T>(BuildContext context,
        {required WidgetBuilder builder, bool isScrollControlled = false, Color? backgroundColor}) =>
    showModalBottomSheet<T>(
        context: context,
        showDragHandle: true,
        isScrollControlled: isScrollControlled,
        backgroundColor: backgroundColor,
        builder: (_) => _Pull(child: Builder(builder: builder)));

class _Pull extends StatefulWidget {
  const _Pull({required this.child});
  final Widget child;
  @override
  State<_Pull> createState() => _PullState();
}

class _PullState extends State<_Pull> {
  late final _scroll = _PullController(this);

  BottomSheet? get _sheet => context.findAncestorWidgetOfExactType<BottomSheet>();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void start() => _sheet?.onDragStart?.call(DragStartDetails());

  /// Bewegt das Menü mit dem Finger. Liefert, was übrig bleibt, wenn es wieder ganz offen ist.
  double move(double delta) {
    final motion = _sheet?.animationController;
    final height = context.findAncestorStateOfType<State<BottomSheet>>()?.context.size?.height ?? 0;
    if (motion == null || height <= 0) return delta;
    if (motion.status == AnimationStatus.reverse) return 0;
    final to = motion.value - delta / height;
    motion.value = to;
    return to > 1 ? (1 - to) * height : 0;
  }

  /// Dieselben Grenzen wie beim Ziehen am Griff. [speed] zählt nach unten, in Pixeln je Sekunde.
  void end(double speed) {
    final sheet = _sheet, motion = sheet?.animationController;
    if (sheet == null || motion == null || motion.status == AnimationStatus.reverse) return;
    final closing = speed > 700 || motion.value < 0.5;
    if (!closing) motion.forward();
    sheet.onDragEnd?.call(DragEndDetails(), isClosing: closing);
    if (closing) sheet.onClosing();
  }

  @override
  Widget build(BuildContext context) => PrimaryScrollController(
      controller: _scroll,
      // Auch Computer mit Touchscreen.
      automaticallyInheritForPlatforms: TargetPlatform.values.toSet(),
      child: widget.child);
}

class _PullController extends ScrollController {
  _PullController(this.pull);
  final _PullState pull;

  @override
  ScrollPosition createScrollPosition(ScrollPhysics physics, ScrollContext context, ScrollPosition? oldPosition) =>
      _PullPosition(pull, physics: physics, context: context, oldPosition: oldPosition);
}

class _PullPosition extends ScrollPositionWithSingleContext {
  _PullPosition(this.pull, {required super.physics, required super.context, super.oldPosition});
  final _PullState pull;

  /// Wer nur an den Anfang der Liste zurück will, soll das Menü nicht aus Versehen schließen.
  bool _fromTop = false;
  bool _pulling = false;

  @override
  Drag drag(DragStartDetails details, VoidCallback dragCancelCallback) {
    _fromTop = pixels <= minScrollExtent;
    return super.drag(details, dragCancelCallback);
  }

  @override
  void applyUserOffset(double delta) {
    if (!_pulling && _fromTop && delta > 0 && pixels <= minScrollExtent) {
      _pulling = true;
      pull.start();
    }
    // Zurück nach oben geht erst das Menü ganz auf, dann scrollt die Liste.
    final rest = _pulling && pixels <= minScrollExtent ? pull.move(delta) : delta;
    if (rest != 0) super.applyUserOffset(rest);
  }

  @override
  void goBallistic(double velocity) {
    if (!_pulling) return super.goBallistic(velocity);
    _pulling = false;
    // Ist die Liste schon weitergescrollt, war das Menü zuletzt ganz offen.
    final scrolled = pixels > minScrollExtent;
    pull.end(scrolled ? 0 : -velocity);
    super.goBallistic(scrolled ? velocity : 0);
  }
}
