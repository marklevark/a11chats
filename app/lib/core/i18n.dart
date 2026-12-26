import '../l10n/de.dart';

/// Übersetzungen je Sprache, Schlüssel ist der englische Text.
/// Für eine neue Sprache reicht eine weitere Datei wie l10n/de.dart.
const languages = <String, (String name, Map<String, String> texts)>{
  'en': ('English', {}),
  'de': ('Deutsch', de),
};

/// Gewählte Sprache der App.
String language = 'en';

/// Übersetzt [text], {0}, {1} … werden durch [args] ersetzt.
String tr(String text, [List<Object?> args = const []]) {
  var s = languages[language]?.$2[text] ?? text;
  for (final (i, a) in args.indexed) {
    s = s.replaceAll('{$i}', '$a');
  }
  return s;
}

/// Frühere Versionen haben Farbnamen auf Deutsch gespeichert.
String englishName(String name) =>
    de.entries.where((e) => e.value == name).map((e) => e.key).firstOrNull ?? name;
