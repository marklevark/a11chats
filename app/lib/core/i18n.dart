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

/// Übersetzt Texte, die eine Bridge schickt. Unbekannte bleiben, wie sie sind.
String trBridge(String text) => text.split('\n\n').map((part) {
      final whole = tr(part);
      if (whole != part) return whole;
      for (final (pattern, key) in _bridgeTexts) {
        if (pattern.firstMatch(part) case final m?) return tr(key, [m[1]]);
      }
      // Nach einem Fehler steht er vor dem Hinweis: "Invalid email address. Enter your …"
      for (final m in '. '.allMatches(part)) {
        final rest = part.substring(m.end), known = tr(rest);
        if (known != rest) return '${trBridge(part.substring(0, m.start))}. $known';
      }
      return part;
    }).join('\n\n');

final _bridgeTexts = [
  for (final key in const [
    'The code was sent to your email ({0})',
    'The code was sent to your Fragment account ({0})',
    'Couldn\'t verify your PIN. Messenger reports {0} attempt remaining.',
    'Couldn\'t verify your PIN. Messenger reports {0} attempts remaining.',
    '{0} rejected that login',
    '{0} rejected that captcha solution',
    '{0} rejected that method',
    '{0} rejected that code',
    'That code was not sent to {0}; please try again',
    'That username is not connected to a {0} account',
    'That email address is not connected to a {0} account',
  ])
    (RegExp('^${RegExp.escape(key).replaceFirst(RegExp.escape('{0}'), '(.+)')}\$'), key),
];

/// Frühere Versionen haben Farbnamen auf Deutsch gespeichert.
String englishName(String name) =>
    de.entries.where((e) => e.value == name).map((e) => e.key).firstOrNull ?? name;
