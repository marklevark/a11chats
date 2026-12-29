import 'dart:math' as math;

import 'package:a11chats/core/i18n.dart';
import 'package:a11chats/chats/swipe.dart';
import 'package:a11chats/motion.dart';
import 'package:a11chats/parts.dart';
import 'package:a11chats/theme.dart';
import 'package:flutter/rendering.dart';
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

  test('Federn kommen am Ziel an, und nur die gewollten schwingen über', () {
    for (final (motion, over) in [(Motion.bouncy, true), (Motion.smooth, true), (Motion.calm, false)]) {
      final way = [for (var i = 0; i <= 100; i++) motion.curve.transform(i / 100)];
      expect((way.first, way.last), (0, 1));
      expect(way[99], closeTo(1, 0.005), reason: 'kein Sprung am Ende');
      expect(way.any((x) => x > 1), over);
      expect(way.every((x) => x >= 0), isTrue);
    }
  });

  group('Bewegung', () {
    Future<void> show(WidgetTester t, String design, Widget child) async {
      final theme = await stored({});
      await t.pumpWidget(MaterialApp(theme: theme.theme(Brightness.light, design), home: Scaffold(body: child)));
    }

    double scale(WidgetTester t) => t
        .widget<ScaleTransition>(find.descendant(of: find.byType(Entrance), matching: find.byType(ScaleTransition)).first)
        .scale
        .value;

    testWidgets('Ein neuer Tab federt nur in Material 3 Expressive herein', (t) async {
      for (final (design, moves) in [('classic', false), ('expressive', true)]) {
        await show(t, design, const Entrance(page: 0, child: Text('A')));
        await t.pumpAndSettle();
        await show(t, design, const Entrance(page: 1, child: Text('B')));
        await t.pump(const Duration(milliseconds: 30));
        expect(scale(t) < 1, moves, reason: design);
        await t.pumpAndSettle();
        expect(scale(t), 1);
      }
    });

    testWidgets('Reduziert das Gerät Animationen, bleibt alles stehen', (t) async {
      t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await show(t, 'expressive', const Entrance(page: 0, child: Text('A')));
      await show(t, 'expressive', const Entrance(page: 1, child: Text('B')));
      await t.pump(const Duration(milliseconds: 30));
      expect(scale(t), 1);
    });

    testWidgets('Eine losgelassene Zeile federt zurück, ohne die andere Seite zu zeigen', (t) async {
      await show(
          t,
          'expressive',
          Swipe(
              onSwipe: (_) async {},
              background: const Text('links'),
              secondaryBackground: const Text('rechts'),
              child: const SizedBox(height: 60, width: double.infinity, child: ColoredBox(color: Colors.white))));
      final row = find.byType(ColoredBox).last, start = t.getTopLeft(row).dx;
      final g = await t.startGesture(t.getCenter(row));
      for (var i = 0; i < 6; i++) {
        await g.moveBy(const Offset(40, 0));
        await t.pump();
      }
      expect(find.text('links'), findsOneWidget);
      await g.up();
      var least = 0.0;
      for (var i = 0; i < 60; i++) {
        await t.pump(const Duration(milliseconds: 16));
        least = math.min(least, t.getTopLeft(row).dx - start);
        expect(find.text('rechts'), findsNothing);
      }
      expect(least, lessThan(-1), reason: 'die Feder schwingt über');
      await t.pumpAndSettle();
      expect(t.getTopLeft(row).dx, start);
    });

    testWidgets('Titel und Navigation haben Farbe, Schriftart und Größe', (t) async {
      for (final brightness in Brightness.values) {
        final theme = (await stored({})).theme(brightness, 'expressive');
        await t.pumpWidget(MaterialApp(
            key: ValueKey(brightness),
            theme: theme,
            home: Scaffold(
                appBar: AppBar(title: const Text('Titel')),
                bottomNavigationBar: NavigationBar(destinations: const [
                  NavigationDestination(icon: Icon(Icons.chat), label: 'Aktiv'),
                  NavigationDestination(icon: Icon(Icons.tune), label: 'Ruhend'),
                ]))));
        for (final (text, size, weight) in [
          ('Titel', 24.0, FontWeight.w500),
          ('Aktiv', 12.0, FontWeight.w700),
          ('Ruhend', 12.0, FontWeight.w500)
        ]) {
          final style = t.renderObject<RenderParagraph>(find.text(text)).text.style!;
          expect((style.fontFamily, style.fontSize, style.fontWeight), ('Roboto', size, weight), reason: text);
          expect(_contrast(style.color!, theme.scaffoldBackgroundColor), greaterThan(4.5), reason: text);
        }
      }
    });

    testWidgets('Betonte Schrift gibt es nur in Material 3 Expressive', (t) async {
      for (final (design, weight) in [('classic', FontWeight.w500), ('expressive', FontWeight.w700)]) {
        late TextTheme text;
        await show(t, design, Builder(builder: (c) {
          text = Theme.of(c).textTheme;
          return const SizedBox();
        }));
        await t.pumpAndSettle();
        expect(text.titleMediumStrong?.fontWeight, weight, reason: design);
      }
    });
  });
}
