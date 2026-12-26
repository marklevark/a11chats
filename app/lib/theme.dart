import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum Look { system, light, dark, black }

const accents = <String, Color>{
  'Aprikose': Color(0xFFE2703A),
  'Pflaume': Color(0xFF7A3E6C),
  'Tinte': Color(0xFF2F4B8F),
  'Lagune': Color(0xFF16788A),
  'Senf': Color(0xFFB98412),
  'Graphit': Color(0xFF56606B),
};

class ThemeSettings extends ChangeNotifier {
  ThemeSettings(this._prefs)
      : look = Look.values.asNameMap()[_prefs.getString('look')] ?? Look.system,
        accent = accents.containsKey(_prefs.getString('accent')) ? _prefs.getString('accent')! : accents.keys.first,
        textScale = _prefs.getDouble('textScale') ?? 1;
  final SharedPreferences _prefs;
  Look look;
  String accent;
  double textScale;

  void update({Look? look, String? accent, double? textScale}) {
    this.look = look ?? this.look;
    this.accent = accent ?? this.accent;
    this.textScale = textScale ?? this.textScale;
    _prefs
      ..setString('look', this.look.name)
      ..setString('accent', this.accent)
      ..setDouble('textScale', this.textScale);
    notifyListeners();
  }

  ThemeMode get mode => switch (look) {
        Look.system => ThemeMode.system,
        Look.light => ThemeMode.light,
        Look.dark || Look.black => ThemeMode.dark,
      };

  ThemeData theme(Brightness brightness) {
    var scheme = ColorScheme.fromSeed(
        seedColor: accents[accent]!, brightness: brightness, dynamicSchemeVariant: DynamicSchemeVariant.tonalSpot);
    if (brightness == Brightness.dark && look == Look.black) {
      scheme = scheme.copyWith(surface: Colors.black, surfaceContainerLow: const Color(0xFF0D0D0D));
    }
    final field = OutlineInputBorder(borderRadius: BorderRadius.circular(10));
    return ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: const AppBarTheme(centerTitle: false),
      inputDecorationTheme: InputDecorationTheme(border: field),
      filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
              minimumSize: const Size(64, 52), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)))),
    );
  }
}
