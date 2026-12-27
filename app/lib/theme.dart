import 'dart:async';

import 'package:matrix/matrix.dart' show Client, UserId;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/i18n.dart';

enum Look { system, light, dark, black }

/// Rundung der Sprechblasen.
enum BubbleShape { round, soft, square }

const accents = <String, Color>{
  'Green': Color(0xFF17825B),
  'Lagoon': Color(0xFF16788A),
  'Ink': Color(0xFF2F5BA8),
  'Plum': Color(0xFF7A3E6C),
  'Apricot': Color(0xFFC65A25),
  'Mustard': Color(0xFF96690A),
  'Graphite': Color(0xFF56606B),
};

/// Farbe der eigenen Sprechblasen: hell und dunkel.
const bubbleColors = <String, (Color, Color)?>{
  'Same as accent': null,
  'Mint': (Color(0xFFD6F2DC), Color(0xFF144D3A)),
  'Sky': (Color(0xFFD7E8FA), Color(0xFF1D3F63)),
  'Peach': (Color(0xFFFBE0D2), Color(0xFF5B3322)),
  'Lilac': (Color(0xFFE9DEF7), Color(0xFF432F5E)),
  'Sand': (Color(0xFFF1E7CB), Color(0xFF4C4120)),
};

/// Chat-Hintergründe: hell und dunkel.
const backgrounds = <String, (Color, Color)>{
  'Linen': (Color(0xFFF2EDE4), Color(0xFF0E1413)),
  'Mist': (Color(0xFFEDF0F2), Color(0xFF111518)),
  'Sage': (Color(0xFFE3ECE2), Color(0xFF101A14)),
  'Sky': (Color(0xFFE2ECF5), Color(0xFF0F1822)),
  'Rosé': (Color(0xFFF6E7E7), Color(0xFF1D1315)),
  'White': (Color(0xFFFFFFFF), Color(0xFF000000)),
};

/// Darstellung, auf allen Geräten gleich. Lokal gespeichert, damit sie schon
/// vor der Anmeldung gilt.
class ThemeSettings extends ChangeNotifier {
  ThemeSettings(this._prefs, [this._client]) {
    _apply({
      for (final k in const ['look', 'accent', 'shape', 'bubble', 'background', 'language']) k: _prefs.getString(k),
      for (final k in const ['textScale']) k: _prefs.getDouble(k),
      for (final k in const ['pattern', 'dense']) k: _prefs.getBool(k),
    });
    _client?.onSync.stream.listen((s) {
      if (s.accountData?.any((e) => e.type == _type) ?? false) _pull();
    });
    _pull();
  }
  static const _type = 'org.a11chats.theme';
  final SharedPreferences _prefs;
  final Client? _client;
  Timer? _push;

  Look look = Look.system;
  String accent = accents.keys.first;
  BubbleShape shape = BubbleShape.soft;
  String bubble = bubbleColors.keys.first;
  String background = backgrounds.keys.first;
  double textScale = 1;
  bool pattern = true, dense = false;

  Map<String, Object?> get _values => {
        'look': look.name,
        'accent': accent,
        'shape': shape.name,
        'bubble': bubble,
        'background': background,
        'textScale': textScale,
        'pattern': pattern,
        'dense': dense,
        'language': language,
      };

  void _apply(Map<String, Object?> v) {
    look = Look.values.asNameMap()[v['look']] ?? look;
    shape = BubbleShape.values.asNameMap()[v['shape']] ?? shape;
    String? known(String key, Map<String, Object?> names) {
      final name = v[key] is String ? englishName(v[key]! as String) : null;
      return names.containsKey(name) ? name : null;
    }

    accent = known('accent', accents) ?? accent;
    bubble = known('bubble', bubbleColors) ?? bubble;
    background = known('background', backgrounds) ?? background;
    if (languages.containsKey(v['language'])) language = v['language']! as String;
    if (v['textScale'] case final num s) textScale = s.toDouble().clamp(0.8, 1.6);
    if (v['pattern'] case final bool b) pattern = b;
    if (v['dense'] case final bool b) dense = b;
  }

  void _pull() {
    final c = _client?.accountData[_type]?.content;
    if (c == null || _push != null) return;
    _apply(c);
    _save();
    notifyListeners();
  }

  void _save() {
    for (final MapEntry(:key, :value) in _values.entries) {
      (switch (value) {
        final String s => _prefs.setString(key, s),
        final double d => _prefs.setDouble(key, d),
        final bool b => _prefs.setBool(key, b),
        _ => null,
      })
          ?.ignore();
    }
  }

  void update({Look? look, String? accent, BubbleShape? shape, String? bubble, String? background, double? textScale, bool? pattern, bool? dense, String? language}) {
    _apply({
      'look': look?.name,
      'accent': accent,
      'shape': shape?.name,
      'bubble': bubble,
      'background': background,
      'textScale': textScale,
      'pattern': pattern,
      'dense': dense,
      'language': language,
    });
    _save();
    notifyListeners();
    final c = _client;
    if (c == null || !c.isLogged()) return;
    // Regler lösen viele Änderungen aus, erst die letzte geht zum Server.
    _push?.cancel();
    _push = Timer(const Duration(seconds: 1), () {
      c.setAccountData(UserId(c.userID!), _type, _values).whenComplete(() => _push = null).ignore();
    });
  }

  ThemeMode get mode => switch (look) {
        Look.system => ThemeMode.system,
        Look.light => ThemeMode.light,
        Look.dark || Look.black => ThemeMode.dark,
      };

  double get radius => switch (shape) { BubbleShape.round => 18, BubbleShape.soft => 12, BubbleShape.square => 4 };

  Color ownBubble(ColorScheme s) {
    final c = bubbleColors[bubble];
    if (c != null) return s.brightness == Brightness.dark ? c.$2 : c.$1;
    // Heller beziehungsweise dunkler Ton der Akzentfarbe
    final h = HSLColor.fromColor(accents[accent]!);
    return s.brightness == Brightness.dark
        ? h.withSaturation((h.saturation * 0.75).clamp(0, 0.55)).withLightness(0.19).toColor()
        : h.withSaturation(h.saturation.clamp(0, 0.62)).withLightness(0.89).toColor();
  }

  Color chatBackground(ColorScheme s, [String? name]) {
    final c = backgrounds[englishName(name ?? '')] ?? backgrounds[background]!;
    if (s.brightness == Brightness.light) return c.$1;
    return look == Look.black ? Colors.black : c.$2;
  }

  ThemeData theme(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final seed = accents[accent]!;
    final base = ColorScheme.fromSeed(seedColor: seed, brightness: brightness);
    final surface = dark ? (look == Look.black ? Colors.black : const Color(0xFF121716)) : Colors.white;
    Color step(double a) => Color.alphaBlend((dark ? Colors.white : Colors.black).withValues(alpha: a), surface);
    final scheme = base.copyWith(
      primary: dark ? base.primary : seed,
      surface: surface,
      surfaceContainerLowest: surface,
      surfaceContainerLow: step(0.03),
      surfaceContainer: step(0.04),
      surfaceContainerHigh: step(0.06),
      surfaceContainerHighest: step(0.08),
      onSurface: dark ? const Color(0xFFE8ECEA) : const Color(0xFF12201B),
      onSurfaceVariant: dark ? const Color(0xFFA3ADA9) : const Color(0xFF56635E),
      outlineVariant: step(0.12),
    );
    return ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: surface,
      appBarTheme: AppBarTheme(centerTitle: false, backgroundColor: surface, surfaceTintColor: Colors.transparent),
      navigationBarTheme: NavigationBarThemeData(backgroundColor: surface, elevation: 0, height: 68),
      navigationRailTheme: NavigationRailThemeData(backgroundColor: step(0.03)),
      floatingActionButtonTheme:
          FloatingActionButtonThemeData(backgroundColor: scheme.primary, foregroundColor: scheme.onPrimary),
      bottomSheetTheme: BottomSheetThemeData(backgroundColor: step(0.02)),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      inputDecorationTheme: InputDecorationTheme(border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))),
      filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
              minimumSize: const Size(64, 52), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)))),
    );
  }

  @override
  void dispose() {
    _push?.cancel();
    super.dispose();
  }
}

/// Eigenes, schlichtes Muster aus kleinen Bögen über der Hintergrundfarbe.
class ChatBackdrop extends StatelessWidget {
  const ChatBackdrop({super.key, required this.color, required this.pattern, required this.child});
  final Color color;
  final bool pattern;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    final line = pattern ? Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.045) : Colors.transparent;
    // Der Hintergrund behält immer die volle Höhe und wird nur abgeschnitten.
    // Geht die Tastatur auf, muss er so nicht in jedem Bild neu gezeichnet werden.
    return Stack(fit: StackFit.expand, children: [
      ClipRect(
          child: OverflowBox(
              alignment: Alignment.topCenter,
              minHeight: height,
              maxHeight: height,
              child: RepaintBoundary(child: CustomPaint(isComplex: true, painter: _Arcs(color, line))))),
      child,
    ]);
  }
}

class _Arcs extends CustomPainter {
  const _Arcs(this.color, this.line);
  final Color color, line;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = color);
    if (line.a == 0) return;
    final p = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.6;
    const step = 44.0;
    for (var row = 0; row * step < size.height + step; row++) {
      for (var col = 0; col * step < size.width + step; col++) {
        final c = Offset(col * step + (row.isOdd ? step / 2 : 0), row * step);
        canvas.drawArc(Rect.fromCircle(center: c, radius: 9), (row * 2 + col * 3) % 4 * 1.5708, 2.2, false, p);
      }
    }
  }

  @override
  bool shouldRepaint(_Arcs old) => old.color != color || old.line != line;
}
