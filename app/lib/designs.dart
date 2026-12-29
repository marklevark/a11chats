import 'package:material_ui/material_ui.dart';

/// Die Farben des Logos, siehe scripts/logo.py.
const logoBlue = Color(0xFF0066FF), logoCyan = Color(0xFF00D2FF);

/// Rundung der Sprechblasen.
enum BubbleShape { round, soft, square }

/// Alle Themes. Der Schlüssel wird gespeichert, das erste ist der Standard.
const designs = <String, Design>{'classic': Classic(), 'expressive': Expressive()};

/// Ein Theme: Formen, Schrift und wie aus der Akzentfarbe alle anderen Farben
/// entstehen. Akzent, Modus und die übrigen Einstellungen gelten in jedem Theme.
abstract class Design {
  const Design(this.name);

  /// Eigenname, wird nicht übersetzt.
  final String name;

  ThemeData build(Color accent, Brightness brightness, {bool black = false});

  double radius(BubbleShape shape);
  Color ownBubble(ColorScheme s, Color accent);
  Color otherBubble(ColorScheme s);
  Color chatBackground(ColorScheme s, Color accent);

  /// Ob Blasen derselben Person an ihrer Seite zu einer Gruppe zusammenrücken.
  bool get joined => false;
}

/// Was ein Theme an eigenen Bausteinen ändert, siehe parts.dart. Ohne Angabe
/// gilt das Aussehen des Standard-Themes.
class DesignParts extends ThemeExtension<DesignParts> {
  const DesignParts({this.raised});

  /// Farbe von Flächen, die auf der Seite liegen. Gesetzt heißt auch: Listen
  /// stehen in abgerundeten Gruppen, dazu kommen die Formen von Material 3 Expressive.
  final Color? raised;

  bool get expressive => raised != null;

  static DesignParts of(BuildContext context) => Theme.of(context).extension<DesignParts>() ?? const DesignParts();

  @override
  DesignParts copyWith({Color? raised}) => DesignParts(raised: raised ?? this.raised);

  @override
  DesignParts lerp(DesignParts? other, double t) => DesignParts(raised: Color.lerp(raised, other?.raised, t));
}

/// Aus dem Blau des Logos allein entstehen violette Flächen. Darum kommen die
/// Töne dort aus der Mitte seines Verlaufs, dazu Cyan als zweite Farbe.
ColorScheme _scheme(Color accent, Brightness brightness, DynamicSchemeVariant variant) {
  ColorScheme from(Color c) => ColorScheme.fromSeed(seedColor: c, brightness: brightness, dynamicSchemeVariant: variant);
  if (accent != logoBlue) return from(accent);
  final s = from(Color.lerp(logoBlue, logoCyan, 0.5)!), c = from(logoCyan);
  return s.copyWith(
      primary: brightness == Brightness.light ? logoBlue : null,
      tertiary: c.primary,
      onTertiary: c.onPrimary,
      tertiaryContainer: c.primaryContainer,
      onTertiaryContainer: c.onPrimaryContainer);
}

/// Das Standard-Theme: ruhige, neutrale Flächen und kräftiger Akzent.
class Classic extends Design {
  const Classic() : super('A11Chats');

  @override
  double radius(BubbleShape shape) =>
      switch (shape) { BubbleShape.round => 18, BubbleShape.soft => 12, BubbleShape.square => 4 };

  /// Heller beziehungsweise dunkler Ton der Akzentfarbe.
  static Color _tone(ColorScheme s, Color accent, {required (double, double) light, required (double, double) dark}) {
    final h = HSLColor.fromColor(accent);
    final (most, lightness) = s.brightness == Brightness.dark ? dark : light;
    return h.withSaturation(h.saturation.clamp(0, most)).withLightness(lightness).toColor();
  }

  @override
  Color ownBubble(ColorScheme s, Color accent) => _tone(s, accent, light: (0.85, 0.88), dark: (0.55, 0.21));

  @override
  Color otherBubble(ColorScheme s) => s.brightness == Brightness.dark ? s.surfaceContainerHighest : s.surface;

  @override
  Color chatBackground(ColorScheme s, Color accent) => _tone(s, accent, light: (0.45, 0.955), dark: (0.25, 0.07));

  @override
  ThemeData build(Color accent, Brightness brightness, {bool black = false}) {
    final dark = brightness == Brightness.dark;
    final base = _scheme(accent, brightness, DynamicSchemeVariant.tonalSpot);
    final surface = dark ? (black ? Colors.black : const Color(0xFF11151B)) : Colors.white;
    Color step(double a) => Color.alphaBlend((dark ? Colors.white : Colors.black).withValues(alpha: a), surface);
    final scheme = base.copyWith(
      primary: dark ? base.primary : accent,
      surface: surface,
      surfaceContainerLowest: surface,
      surfaceContainerLow: step(0.03),
      surfaceContainer: step(0.04),
      surfaceContainerHigh: step(0.06),
      surfaceContainerHighest: step(0.08),
      onSurface: dark ? const Color(0xFFE7EBF1) : const Color(0xFF111B2B),
      onSurfaceVariant: dark ? const Color(0xFFB0B9C5) : const Color(0xFF556070),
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
}

/// Material 3 Expressive: getönte Flächen, kräftige Farben, große Rundungen
/// und Knöpfe, die beim Drücken ihre Form ändern.
class Expressive extends Design {
  const Expressive() : super('Material 3 Expressive');

  @override
  bool get joined => true;

  @override
  double radius(BubbleShape shape) =>
      switch (shape) { BubbleShape.round => 26, BubbleShape.soft => 20, BubbleShape.square => 10 };

  @override
  Color ownBubble(ColorScheme s, Color accent) => s.brightness == Brightness.dark
      ? s.primaryContainer
      : Color.lerp(s.primaryContainer, s.primaryFixedDim, 0.5)!;

  @override
  Color otherBubble(ColorScheme s) => s.surface;

  @override
  Color chatBackground(ColorScheme s, Color accent) => s.surfaceContainerLow;

  @override
  ThemeData build(Color accent, Brightness brightness, {bool black = false}) {
    const variant = StyleVariant.material3Expressive;
    final dark = brightness == Brightness.dark;
    final base = _scheme(accent, brightness, DynamicSchemeVariant.vibrant);
    // Die Seite ist getönt, was darauf liegt, hebt sich davon ab. surface ist in
    // dieser App die Farbe des Aufliegenden: Blasen, Eingabezeile, Listen.
    final page = dark ? (black ? Colors.black : base.surfaceContainerLowest) : base.surfaceContainer;
    final raised = dark ? base.surfaceContainer : base.surfaceBright;
    final scheme = base.copyWith(surface: raised, surfaceContainerLow: page);
    const thumb = WidgetStateProperty<Icon?>.fromMap({WidgetState.selected: Icon(Icons.check), WidgetState.any: Icon(Icons.close)});
    // Leisten bekommen ihren Schriftstil fertig, sie fragen nicht selbst nach dem betonten.
    // Die Maße kommen zuerst: Sie erben nichts und würden Schriftart und Farbe sonst verwerfen.
    TextStyle style(TextStyle? size, Color color) =>
        size!.merge(Typography.mountainView.titleLarge).copyWith(color: color);
    const sizes = Typography.englishLike2025;
    final label = style(sizes.labelMedium, scheme.onSurfaceVariant);
    final active = style(sizes.labelMediumEmphasized, scheme.onSurface);
    return ThemeData(
      colorScheme: scheme,
      extensions: [DesignParts(raised: raised)],
      typography: Typography.material2025(platform: TargetPlatform.android, colorScheme: scheme),
      scaffoldBackgroundColor: page,
      appBarTheme: AppBarTheme(
          centerTitle: false,
          backgroundColor: page,
          surfaceTintColor: Colors.transparent,
          titleTextStyle: style(sizes.headlineSmallEmphasized, scheme.onSurface)),
      // Auf Android ist das der übliche Übergang, dort mit Vorschau beim Zurückwischen.
      pageTransitionsTheme: PageTransitionsTheme(builders: {
        ...const PageTransitionsTheme().builders,
        TargetPlatform.android: PredictiveBackPageTransitionsBuilder(fallbackColor: page),
        TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(backgroundColor: page),
        TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(backgroundColor: page),
      }),
      navigationBarTheme: NavigationBarThemeData(
          backgroundColor: page,
          elevation: 0,
          height: 64,
          labelTextStyle: WidgetStateProperty.fromMap({WidgetState.selected: active, WidgetState.any: label})),
      navigationRailTheme: NavigationRailThemeData(
          backgroundColor: page, selectedLabelTextStyle: active, unselectedLabelTextStyle: label),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
          variant: variant, backgroundColor: scheme.primary, foregroundColor: scheme.onPrimary),
      iconButtonTheme: const IconButtonThemeData(variant: variant),
      filledButtonTheme: const FilledButtonThemeData(variant: variant),
      outlinedButtonTheme: const OutlinedButtonThemeData(variant: variant),
      elevatedButtonTheme: const ElevatedButtonThemeData(variant: variant),
      textButtonTheme: const TextButtonThemeData(variant: variant),
      // Ausgewähltes wird rund, der Rest bleibt eckiger.
      chipTheme: ChipThemeData(
          shape: WidgetStateOutlinedBorder.resolveWith((states) => states.contains(WidgetState.selected)
              ? const StadiumBorder()
              : RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)))),
      switchTheme: const SwitchThemeData(thumbIcon: thumb),
      // ignore: deprecated_member_use, der Schalter für das neue Aussehen, bis es Standard wird
      sliderTheme: const SliderThemeData(year2023: false),
      // ignore: deprecated_member_use
      progressIndicatorTheme: const ProgressIndicatorThemeData(year2023: false),
      popupMenuTheme:
          PopupMenuThemeData(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)), color: scheme.surfaceContainerHigh),
      bottomSheetTheme: BottomSheetThemeData(backgroundColor: dark ? base.surfaceContainerLow : page),
      snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
      inputDecorationTheme: InputDecorationTheme(border: OutlineInputBorder(borderRadius: BorderRadius.circular(16))),
    );
  }
}
