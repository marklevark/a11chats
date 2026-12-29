import 'dart:math' as math;

import 'package:a11chats/core/i18n.dart';
import 'package:a11chats/parts.dart';
import 'package:a11chats/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

void main() {
  Future<ThemeSettings> stored(Map<String, Object> values) async {
    SharedPreferences.setMockInitialValues(values);
    return ThemeSettings(await SharedPreferences.getInstance());
  }

  tearDown(() => language = 'en');

  test('Ohne Auswahl gelten Standard-Theme und Logofarbe', () async {
    final theme = await stored({});
    expect(theme.design, 'classic');
    expect(theme.accent, 'Blue');
    expect(theme.theme(Brightness.light).colorScheme.primary, logoBlue);
  });

  test('Alte Standardfarben werden einmal ersetzt, selbst gewählte bleiben', () async {
    var theme = await stored({'accent': 'Green', 'background': 'Linen', 'shape': 'round'});
    expect((theme.accent, theme.background, theme.shape), ('Blue', 'Same as accent', BubbleShape.round));
    // Frühere Versionen haben die Namen auf Deutsch gespeichert.
    theme = await stored({'accent': 'Grün', 'background': 'Leinen'});
    expect((theme.accent, theme.background), ('Blue', 'Same as accent'));
    theme = await stored({'accent': 'Plum', 'background': 'Mist'});
    expect((theme.accent, theme.background), ('Plum', 'Mist'));

    // Wer jetzt Grün wählt, behält es.
    theme.update(accent: 'Green', background: 'Linen');
    theme = ThemeSettings(await SharedPreferences.getInstance());
    expect((theme.accent, theme.background), ('Green', 'Linen'));
  });

  test('Das gewählte Theme bleibt gespeichert, Unbekanntes wird übergangen', () async {
    var theme = await stored({});
    theme.update(design: 'expressive');
    theme = ThemeSettings(await SharedPreferences.getInstance());
    expect(theme.design, 'expressive');
    expect(theme.accent, 'Blue');
    theme = await stored({'design': 'gibt es nicht'});
    expect(theme.design, 'classic');
  });

  test('Text und Knöpfe sind in jedem Theme mit jeder Farbe gut lesbar', () async {
    final theme = await stored({});
    final weak = <String>[];
    for (final design in designs.keys) {
      for (final accent in accents.keys) {
        for (final look in [Look.light, Look.dark, Look.black]) {
          theme.update(design: design, accent: accent, look: look);
          final t = theme.theme(look == Look.light ? Brightness.light : Brightness.dark), s = t.colorScheme;
          void check(String what, Color a, Color b, double least) {
            final c = _contrast(a, b);
            if (c < least) weak.add('$design $accent ${look.name}: $what ${c.toStringAsFixed(2)}');
          }

          for (final bubble in bubbleColors.keys) {
            theme.update(bubble: bubble);
            check('Text in eigener Blase $bubble', s.onSurface, theme.ownBubble(s), 7);
          }
          theme.update(bubble: bubbleColors.keys.first);
          check('Text in fremder Blase', s.onSurface, theme.otherBubble(s), 7);
          check('Text auf der Seite', s.onSurface, t.scaffoldBackgroundColor, 7);
          check('Nebentext auf der Seite', s.onSurfaceVariant, t.scaffoldBackgroundColor, 4.5);
          check('Nebentext in Listen', s.onSurfaceVariant, s.surface, 4.5);
          check('Nebentext in Ausgewähltem', s.onSurfaceVariant, s.secondaryContainer, 4.5);
          check('Akzent in Listen', s.primary, s.surface, 4);
          check('Knopf', s.onPrimary, s.primary, 4);
        }
      }
    }
    expect(weak, isEmpty);
  });

  testWidgets('Zeilen stehen nur in Material 3 Expressive in einer Gruppe', (t) async {
    final theme = await stored({});
    Future<void> show(String design) => t.pumpWidget(MaterialApp(
        key: ValueKey(design),
        theme: theme.theme(Brightness.light, design),
        home: Scaffold(
            body: Builder(
                builder: (context) => ListView(children: [
                      ...section(context, const [ListTile(title: Text('Eins')), SizedBox.shrink(), ListTile(title: Text('Zwei'))],
                          divider: const Divider()),
                      const Busy(),
                    ])))));
    await show('classic');
    expect(find.byType(ClipRRect), findsNothing);
    expect(find.byType(Divider), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await show('expressive');
    expect(find.ancestor(of: find.text('Zwei'), matching: find.byType(ClipRRect)), findsOneWidget);
    expect(find.byType(Divider), findsNothing);
    expect(find.byType(LoadingIndicator), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
