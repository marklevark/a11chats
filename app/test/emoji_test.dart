import 'dart:io';
import 'dart:ui' as ui;

import 'package:a11chats/chats/emoji_picker.dart';
import 'package:a11chats/core/emojis.dart';
import 'package:a11chats/core/i18n.dart';
import 'package:a11chats/l10n/de.dart';
import 'package:a11chats/l10n/emojis.dart';
import 'package:a11chats/theme.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matrix/matrix.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _shots = Platform.environment['A11_SHOTS'];

void main() {
  tearDown(() => language = 'en');

  test('Zu jedem Emoji gibt es Namen auf Englisch und Deutsch, jede Gruppe ist übersetzt', () {
    final all = emojis.values.expand((g) => g).toList();
    expect(all.length, greaterThan(1800));
    expect({for (final e in all) e.text}, hasLength(all.length));
    // Fehlt eine Sprache, sucht die App nur auf Englisch.
    expect(emojiNames.keys, containsAll(['en', 'de']));
    for (final MapEntry(:key, :value) in emojiNames.entries) {
      final lines = value.split('\n');
      expect(lines, hasLength(all.length), reason: key);
      expect(lines.where((l) => l.startsWith('|')), isEmpty, reason: key);
    }
    expect(emojis.keys.where((g) => !de.containsKey(g)), isEmpty);
  });

  test('Hauttöne', () {
    expect(emojiOf('👍').tones, ['👍🏻', '👍🏼', '👍🏽', '👍🏾', '👍🏿']);
    expect(emojiOf('☝').text, '☝️');
    expect(emojiOf('☝️').tones.first, '☝🏻');
    expect(emojiOf('👍🏽').text, '👍🏽');
    expect(emojiOf('👍🏽').tones, hasLength(5));
    expect(emojiOf('🎉').tones, isEmpty);
    expect(emojiOf('unbekannt').text, 'unbekannt');
  });

  test('Suche in der Sprache der App und auf Englisch', () {
    List<String> find(String q) => [for (final e in searchEmojis(q)) e.text];
    expect(find('red heart').first, '❤️');
    expect(find('daumen'), isEmpty);
    language = 'de';
    expect(find('rotes Herz').first, '❤️');
    expect(find('herz rot'), contains('❤️'));
    expect(find('Daumen').take(2), ['👍', '👎']);
    expect(find('thumbs up').first, '👍');
    expect(find('konfeti'), contains('🎉'), reason: 'Tippfehler');
    expect(find('deutschland').first, '🇩🇪');
    expect(find('  '), isEmpty);
    expect(find('qqqxxyz'), isEmpty);
  });

  group('Auswahl', () {
    late Room room;
    late RecentEmojis recent;
    String? picked;
    final shot = GlobalKey();

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final client = Client('test', database: _NoDatabase());
      room = Room(id: RoomId('!r:example.org'), client: client);
      RecentEmojis.of[client] = recent = RecentEmojis(await SharedPreferences.getInstance());
      picked = null;
    });

    void allow(List<String> list) =>
        // ignore: invalid_use_of_internal_member
        room.setState(StrippedStateEvent(
            type: 'com.beeper.room_features',
            content: {'allowed_reactions': list},
            senderId: UserId('@bot:example.org'),
            stateKey: ''));

    Future<void> open(WidgetTester t, {Color? background, double keyboard = 0}) async {
      t.view
        ..physicalSize = const Size(720, 1500)
        ..devicePixelRatio = 2
        ..viewInsets = FakeViewPadding(bottom: keyboard * 2);
      addTearDown(t.view.reset);
      if (_shots != null) {
        await t.runAsync(() async {
          final fonts = '${File(Platform.resolvedExecutable).parent.parent.parent.parent.path}/artifacts/material_fonts';
          for (final (family, path) in [
            ('Roboto', '$fonts/Roboto-Regular.ttf'),
            ('MaterialIcons', '$fonts/MaterialIcons-Regular.otf'),
            ('Emoji', '/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf'),
          ]) {
            await (FontLoader(family)..addFont(File(path).readAsBytes().then((b) => b.buffer.asByteData()))).load();
          }
        });
      }
      final look = ThemeSettings(await SharedPreferences.getInstance()).theme(Brightness.light);
      await t.pumpWidget(RepaintBoundary(
          key: shot,
          child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: look.copyWith(textTheme: look.textTheme.apply(fontFamilyFallback: const ['Emoji'])),
              home: Builder(
                  builder: (c) => Scaffold(
                      body: TextButton(
                          onPressed: () async => picked = await pickReaction(c, room, background: background),
                          child: const Text('los')))))));
      await t.tap(find.text('los'));
      await t.pumpAndSettle();
    }

    Future<void> save(WidgetTester t, String name) async {
      if (_shots == null) return;
      await t.runAsync(() async {
        final image = await (shot.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('$_shots/$name.png').writeAsBytes(png!.buffer.asUint8List());
      });
    }

    testWidgets('Gruppe anspringen, auswählen, danach steht es unter den zuletzt benutzten', (t) async {
      await open(t);
      await save(t, 'emoji_sheet');
      expect(find.byTooltip('Recently used'), findsNothing);
      expect(find.text('🇩🇪'), findsNothing);
      for (final group in ['Animals & Nature', 'Food & Drink', 'Objects']) {
        await t.tap(find.byTooltip(group));
        await t.pumpAndSettle();
        final bar = t.getBottomLeft(find.byTooltip(group)).dy;
        expect(t.getTopLeft(find.text(group)).dy - bar, inInclusiveRange(0, 30), reason: group);
        expect(t.widget<IconButton>(find.widgetWithIcon(IconButton, switch (group) {
          'Animals & Nature' => Icons.pets,
          'Food & Drink' => Icons.restaurant,
          _ => Icons.lightbulb_outline,
        })).isSelected, isTrue);
      }
      await t.tap(find.byTooltip('Animals & Nature'));
      await t.pumpAndSettle();
      await t.tap(find.text('🐵'));
      await t.pumpAndSettle();
      expect(picked, '🐵');
      expect(recent.all, ['🐵']);
      await open(t);
      expect(find.text('Recently used'), findsOneWidget);
      expect(find.text('🐵'), findsOneWidget);
    });

    testWidgets('Suchen mit offener Tastatur, langes Drücken zeigt Hauttöne', (t) async {
      await open(t, background: const Color(0xFF111A1F), keyboard: 300);
      await t.enterText(find.byType(TextField), 'thumbs');
      await t.pumpAndSettle();
      await save(t, 'emoji_search_dark');
      expect(t.getBottomLeft(find.text('👍')).dy, lessThan(450));
      await t.longPress(find.text('👍'));
      await t.pumpAndSettle();
      await save(t, 'emoji_tones');
      await t.tap(find.text('👍🏽'));
      await t.pumpAndSettle();
      expect(picked, '👍🏽');
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('Nichts gefunden, danach führt eine Gruppe zurück zur Liste', (t) async {
      await open(t);
      await t.enterText(find.byType(TextField), 'qqqxxyz');
      await t.pumpAndSettle();
      expect(find.text('No emoji found.'), findsOneWidget);
      await t.tap(find.byTooltip('Flags'));
      await t.pumpAndSettle();
      expect(find.text('🏁'), findsOneWidget);
    });

    testWidgets('Erlaubt der Chat nur bestimmte, gibt es nur die', (t) async {
      allow(['🔥', '❤', 'mxc://example.org/eigenes', '👍']);
      await open(t);
      expect([for (final x in ['🔥', '❤️', '👍', '😀']) find.text(x).evaluate().length], [1, 1, 1, 0]);
      expect(find.textContaining('mxc'), findsNothing);
      await t.enterText(find.byType(TextField), 'face');
      await t.pumpAndSettle();
      expect(find.text('No emoji found.'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'heart');
      await t.pumpAndSettle();
      await t.tap(find.text('❤️'));
      await t.pumpAndSettle();
      expect(picked, '❤️');
      expect(recent.all, isEmpty);
    });
  });
}

class _NoDatabase extends Fake implements DatabaseApi {}
