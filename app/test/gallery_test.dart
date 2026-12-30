import 'dart:io';
import 'dart:ui' as ui;

import 'package:a11chats/chats/bubble.dart';
import 'package:a11chats/chats/forward_page.dart';
import 'package:a11chats/chats/gallery.dart';
import 'package:a11chats/chats/image_editor.dart';
import 'package:a11chats/chats/links.dart';
import 'package:a11chats/theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart' hide Visibility;
// ignore: implementation_imports
import 'package:matrix/src/models/timeline_chunk.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Ordner für Bilder der Oberfläche, zum Ansehen beim Entwickeln.
final _shots = Platform.environment['A11_SHOTS'];

void main() {
  late Client client;
  late Room room;
  final files = <String, Uint8List>{};

  setUpAll(() async {
    await initializeDateFormatting();
    client = Client('test', database: _Files(files))..userID = UserId('@me:example.org');
    room = Room(id: RoomId('!a:example.org'), client: client);
  });

  Event message(String id, Map<String, Object?> content,
          {String from = '@me:example.org', int minute = 0, EventStatus status = EventStatus.synced}) =>
      Event(
          content: content,
          type: EventTypes.Message,
          eventId: EventId(id),
          senderId: UserId(from),
          status: status,
          originServerTs: DateTime(2026, 10, 8, 12, minute),
          room: room);

  Event photo(String id,
          {String from = '@me:example.org',
          int minute = 0,
          int w = 400,
          int h = 300,
          String? caption,
          String? replyTo,
          EventStatus status = EventStatus.synced}) =>
      message(
          id,
          {
            'msgtype': 'm.image',
            'body': caption ?? '$id.png',
            'filename': '$id.png',
            'url': 'mxc://example.org/$id',
            'info': {'w': w, 'h': h, 'size': 10, 'mimetype': 'image/png'},
            if (replyTo != null)
              'm.relates_to': {
                'm.in_reply_to': {'event_id': replyTo}
              },
          },
          from: from,
          minute: minute,
          status: status);

  Future<void> paint(String id, int w, int h, Color color) async {
    final r = ui.PictureRecorder();
    Canvas(r)
      ..drawRect(Offset.zero & Size(w.toDouble(), h.toDouble()), Paint()..color = color)
      ..drawRect(Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()).deflate(10),
          Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 6)
      ..drawCircle(Offset(w / 2, h / 2), 40, Paint()..color = Colors.white70);
    final image = await r.endRecording().toImage(w, h);
    files['mxc://example.org/$id'] = (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
  }

  List<List<String>> ids(List<Event> events) =>
      [for (final row in groupMedia(events, (e) => e)) [for (final e in row) e.eventId]];

  test('Erst ab drei Bildern in Folge entsteht ein Stapel', () {
    final text = message('t', {'msgtype': 'm.text', 'body': 'Hallo'});
    expect(ids([photo('b'), photo('a')]), [['b'], ['a']]);
    expect(ids([photo('c'), photo('b'), photo('a')]), [['c', 'b', 'a']]);
    expect(ids([photo('d'), photo('c'), text, photo('b'), photo('a')]), [['d'], ['c'], ['t'], ['b'], ['a']]);
  });

  test('Ein Stapel endet bei anderer Person, Pause, zweitem Text, Antwort und Fehler', () {
    expect(ids([photo('d', from: '@x:example.org'), photo('c'), photo('b'), photo('a')]), [['d'], ['c', 'b', 'a']]);
    expect(ids([photo('d', minute: 40), photo('c', minute: 2), photo('b', minute: 1), photo('a')]),
        [['d'], ['c', 'b', 'a']]);
    expect(ids([photo('c'), photo('b'), photo('a', caption: 'Text')]), [['c', 'b', 'a']]);
    expect(ids([photo('d', caption: '2'), photo('c', caption: '1'), photo('b'), photo('a')]), [['d'], ['c', 'b', 'a']]);
    expect(ids([photo('c'), photo('b', replyTo: 'x'), photo('a')]), [['c'], ['b'], ['a']]);
    expect(ids([photo('c'), photo('b', status: EventStatus.error), photo('a')]), [['c'], ['b'], ['a']]);
  });

  test('Bilder behalten ihr Format', () {
    Size size(double w, double h) => mediaSize(w, h, maxWidth: 300, maxHeight: 400);
    expect(size(1600, 1200), const Size(300, 225));
    expect(size(900, 1600), const Size(225, 400));
    expect(size(100, 5000), const Size(160, 400), reason: 'extrem schmal wird beschnitten');
    expect(size(0, 0).aspectRatio, closeTo(4 / 3, 0.001));
  });

  final shot = GlobalKey();

  /// Bilder werden außerhalb der Testzeit geladen und entpackt.
  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> save(WidgetTester t, String name) async {
    if (_shots == null) return;
    await t.runAsync(() async {
      final image = await (shot.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('$_shots/$name.png').writeAsBytes(png!.buffer.asUint8List());
    });
  }

  void phone(WidgetTester t) {
    t.view.physicalSize = const Size(800, 1700);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
  }

  testWidgets('Im Verlauf: Bild ohne Rand, Text hängt daran, Stapel öffnet das vordere Bild', (t) async {
    phone(t);
    SharedPreferences.setMockInitialValues({'look': 'black'});
    final theme = ThemeSettings(await SharedPreferences.getInstance());
    final stack = [photo('s1'), photo('s2'), photo('s3'), photo('s4')];
    final other = [photo('o1', from: '@x:example.org'), photo('o2'), photo('o3', caption: 'Drei Bilder mit Text')];
    final wide = photo('wide', w: 400, h: 300);
    final tall = photo('tall', w: 300, h: 500, from: '@x:example.org', caption: 'Ein Text zum Bild, der länger ist');
    final all = [wide, tall, ...stack, ...other];
    await t.runAsync(() async {
      for (final (i, e) in all.indexed) {
        await paint(e.eventId, e.infoMap['w']! as int, e.infoMap['h']! as int, Colors.primaries[i * 2 % 17]);
      }
    });
    final timeline = Timeline(room: room, chunk: TimelineChunk(events: all));
    addTearDown(timeline.cancelSubscriptions);
    final opened = <String>[];
    Widget bubble(Event e, [List<Event> stack = const []]) => MessageBubble(
        event: e,
        stack: stack,
        timeline: timeline,
        receipts: ReadReceipts(timeline),
        theme: theme,
        first: true,
        showName: false,
        onReply: null,
        onActions: () {},
        onOpen: () => opened.add(e.eventId),
        onReact: (_, _) {});
    await t.pumpWidget(RepaintBoundary(
        key: shot,
        child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: theme.theme(Brightness.dark),
            home: Scaffold(
                body: ListView(children: [
              bubble(stack.first, stack),
              bubble(wide),
              bubble(tall),
              bubble(other.first, other),
            ])))));
    await settle(t);
    await save(t, 'chat');
    expect(find.byType(CircularProgressIndicator), findsNothing);
    final frame = find.byType(MediaFrame);
    final image = t.getSize(find.descendant(of: frame.at(0), matching: find.byType(Image)));
    expect(image.aspectRatio, closeTo(4 / 3, 0.01));
    expect(t.getSize(frame.at(0)), image, reason: 'kein Rand um das Bild');
    // Von vier Bildern sind drei zu sehen.
    expect(find.descendant(of: find.byType(MediaStack).first, matching: find.byType(Image)), findsNWidgets(3));

    final below = find.textContaining('Ein Text zum Bild');
    expect(below, findsOneWidget);
    expect(t.getTopLeft(below).dy, lessThan(t.getBottomLeft(find.descendant(of: frame.at(1), matching: find.byType(Image))).dy + 12));

    await t.tap(find.byType(MediaStack).first);
    await t.tap(frame.at(0));
    expect(opened, ['s1', 'wide']);

    await t.drag(find.byType(ListView), const Offset(0, -900));
    await settle(t);
    await save(t, 'chat_text');
    expect(find.textContaining('Drei Bilder mit Text'), findsOneWidget);
  });

  testWidgets('Geteilter Beitrag: Knopf statt Link, auch bei schmalem Bild und im Vollbild', (t) async {
    phone(t);
    SharedPreferences.setMockInitialValues({'look': 'black'});
    final theme = ThemeSettings(await SharedPreferences.getInstance());
    const reel = 'https://www.instagram.com/reel/Abc/', link = '[$reel]($reel?id=1&is_sponsored=false)';
    final all = [
      photo('r1', w: 300, h: 500, from: '@x:example.org', caption: link),
      photo('r2', w: 100, h: 900, caption: link),
      photo('r3', w: 400, h: 200, from: '@x:example.org', caption: 'Ein Titel\n\n$link'),
      message('r4', {'msgtype': 'm.text', 'body': link}, from: '@x:example.org'),
    ];
    expect(ids(all.sublist(0, 3)), [['r1'], ['r2'], ['r3']]);
    await t.runAsync(() async {
      for (final (i, e) in all.take(3).indexed) {
        await paint(e.eventId, e.infoMap['w']! as int, e.infoMap['h']! as int, Colors.primaries[i * 4]);
      }
    });
    final timeline = Timeline(room: room, chunk: TimelineChunk(events: all));
    addTearDown(timeline.cancelSubscriptions);
    Widget app(Widget home) => RepaintBoundary(
        key: shot,
        child: MaterialApp(debugShowCheckedModeBanner: false, theme: theme.theme(Brightness.dark), home: home));
    await t.pumpWidget(app(Scaffold(
        body: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final e in all)
        MessageBubble(
            event: e,
            timeline: timeline,
            receipts: ReadReceipts(timeline),
            theme: theme,
            first: true,
            showName: false,
            onReply: null,
            onActions: () {},
            onOpen: () {},
            onReact: (_, _) {}),
    ])))));
    await settle(t);
    await save(t, 'post');
    expect(find.text('View reel'), findsNWidgets(4));
    expect(find.textContaining('instagram.com', findRichText: true), findsNothing);
    expect(find.textContaining('Ein Titel', findRichText: true), findsOneWidget);
    await t.drag(find.byType(SingleChildScrollView), const Offset(0, -900));
    await settle(t);
    await save(t, 'post_more');

    await t.pumpWidget(app(MediaViewer(
        events: [all.first],
        start: 0,
        display: (e) => e,
        actions: (_) => const [],
        onForward: (_) async {},
        canReply: (_) => false,
        onReply: (_, _) async => true,
        canReact: (_) => false,
        reactions: (_) => const {},
        onReact: (_, _) async {},
        older: (_) async => const [])));
    await settle(t);
    await t.tapAt(t.getCenter(find.byType(PageView)));
    await settle(t);
    await save(t, 'post_viewer');
    expect(find.byType(PostButton), findsOneWidget);
  });

  testWidgets('Vollbild: nur das Bild, Tippen zeigt die Leiste, Wischen blättert und lädt nach', (t) async {
    phone(t);
    final all = [
      for (var i = 0; i < 6; i++) photo('v$i', w: 400, h: 300, minute: 30 - i, caption: i == 1 ? 'Unterschrift' : null)
    ];
    await t.runAsync(() async {
      for (final (i, e) in all.indexed) {
        await paint(e.eventId, 400, 300, Colors.primaries[i * 2]);
      }
    });
    final asked = <String>[];
    final done = <String>[];
    final mine = <String>{};
    await t.pumpWidget(RepaintBoundary(
        key: shot,
        child: MaterialApp(
            debugShowCheckedModeBanner: false,
            home: Builder(
                builder: (c) => TextButton(
                    onPressed: () => Navigator.of(c).push(MaterialPageRoute<void>(
                        builder: (_) => MediaViewer(
                            events: all.sublist(0, 4),
                            start: 0,
                            display: (e) => e,
                            actions: (e) => [
                                  MediaAction(Icons.edit_outlined, 'Edit', () async {}),
                                  MediaAction(Icons.share_outlined, 'Share', () async {}),
                                  MediaAction(Icons.star_outline, 'Bookmark', () async => done.add('mark ${e.eventId}')),
                                  MediaAction(Icons.delete_outline, 'Delete', () async => done.add('delete'),
                                      closes: true, apart: true),
                                ],
                            onForward: (e) async => done.add('forward ${e.eventId}'),
                            canReply: (_) => true,
                            onReply: (e, text) async {
                              done.add('$text ${e.eventId}');
                              return true;
                            },
                            canReact: (_) => true,
                            reactions: (_) => mine,
                            onReact: (e, emoji) async => mine.contains(emoji) ? mine.remove(emoji) : mine.add(emoji),
                            older: (e) async {
                              asked.add(e.eventId);
                              return e.eventId == 'v3' ? all.sublist(4) : const [];
                            }))),
                    child: const Text('los'))))));
    await t.tap(find.text('los'));
    await t.pump();
    await settle(t);
    await save(t, 'viewer');
    expect(find.byType(AppBar), findsNothing);
    expect(asked, isEmpty);
    final centre = t.getCenter(find.byType(PageView));

    await t.tapAt(centre);
    await settle(t);
    expect(find.text('You'), findsOneWidget);
    expect(find.byTooltip('Save'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Reply'), findsOneWidget);

    // Nach rechts wischen führt zum vorherigen, älteren Bild.
    await t.fling(find.byType(PageView), const Offset(300, 0), 1500);
    await settle(t);
    expect(find.text('Unterschrift'), findsOneWidget);
    expect(asked, ['v3']);
    await t.tap(find.byTooltip('More'));
    await settle(t);
    await save(t, 'viewer_menu');
    await t.tap(find.text('Bookmark'));
    await settle(t);
    expect(done, ['mark v1']);

    await t.tap(find.byTooltip('Forward'));
    await t.tap(find.byTooltip('React with 👍'));
    await settle(t);
    expect(mine, {'👍'});
    await t.tap(find.byTooltip('More reactions'));
    await settle(t);
    await t.enterText(find.widgetWithText(TextField, 'Search emojis'), 'party popper');
    await settle(t);
    await t.tap(find.byTooltip('React with 🎉'));
    await settle(t);
    expect(mine, {'👍', '🎉'});
    await t.enterText(find.byType(TextField), 'Schön!');
    await settle(t);
    // Mit offener Tastatur bleibt die Leiste beim Tippen aufs Bild stehen.
    await t.tapAt(centre);
    await settle(t);
    expect(find.byType(AppBar), findsOneWidget);
    await t.tap(find.byTooltip('Send'));
    await settle(t);
    expect(done, ['mark v1', 'forward v1', 'Schön! v1']);
    expect(find.byType(MediaViewer), findsOneWidget);

    await t.fling(find.byType(PageView), const Offset(-300, 0), 1500);
    await settle(t);
    expect(find.text('Unterschrift'), findsNothing);
    for (var i = 0; i < 7; i++) {
      await t.fling(find.byType(PageView), const Offset(300, 0), 1500);
      await settle(t);
    }
    expect(asked, ['v3', 'v5'], reason: 'am Anfang des Verlaufs wird nicht weiter gefragt');

    await t.tapAt(centre);
    await settle(t);
    expect(find.byType(AppBar), findsNothing);

    // Vergrößern mit zwei Fingern, danach verschiebt Wischen das Bild statt zu blättern.
    final a = await t.startGesture(centre - const Offset(20, 0), pointer: 11);
    final b = await t.startGesture(centre + const Offset(20, 0), pointer: 12);
    await t.pump();
    for (var i = 0; i < 6; i++) {
      await a.moveBy(const Offset(-15, 0));
      await b.moveBy(const Offset(15, 0));
      await t.pump();
    }
    await a.up();
    await b.up();
    await settle(t);
    final zoom = t.widget<InteractiveViewer>(find.byType(InteractiveViewer).hitTestable().first).transformationController!;
    expect(zoom.value.getMaxScaleOnAxis(), greaterThan(1.5));
    final pages = t.widget<PageView>(find.byType(PageView)).controller!;
    final page = pages.page;
    await t.fling(find.byType(PageView), const Offset(-300, 0), 1500);
    await settle(t);
    expect(pages.page, page);
  });

  test('Weiterleiten nimmt nur mit, was zum Bild gehört', () {
    final c = forwardContent(photo('a', caption: 'Text', replyTo: 'x'), room);
    expect(c.keys, unorderedEquals(['msgtype', 'body', 'filename', 'info', 'url']));
  });

  testWidgets('Bearbeiten: drehen, zuschneiden, zeichnen, rückgängig', (t) async {
    phone(t);
    await t.runAsync(() => paint('edit', 400, 300, Colors.blue));
    MatrixImageFile? result;
    await t.pumpWidget(RepaintBoundary(
        key: shot,
        child: MaterialApp(
            debugShowCheckedModeBanner: false,
            home: Builder(
                builder: (c) => TextButton(
                    onPressed: () async => result = await Navigator.of(c).push(MaterialPageRoute<MatrixImageFile>(
                        builder: (_) => ImageEditor(bytes: files['mxc://example.org/edit']!))),
                    child: const Text('los'))))));
    await t.tap(find.text('los'));
    await t.pump();
    await settle(t);
    final area = find.descendant(of: find.byType(ImageEditor), matching: find.bySemanticsLabel('Photo'));
    final centre = t.getCenter(area);
    Color? at(img.Image i, int x, int y) {
      final p = i.getPixel(x, y);
      return Color.fromARGB(255, p.r.toInt(), p.g.toInt(), p.b.toInt());
    }

    await t.tap(find.byTooltip('Rotate'));
    await t.pump();
    // Das gedrehte Bild ist 368 breit und 491 hoch. Die obere linke Ecke bis zur Mitte ziehen.
    await t.tap(find.byTooltip('Crop'));
    await t.pump();
    await t.dragFrom(centre - const Offset(184, 245), const Offset(184, 245), touchSlopX: 0, touchSlopY: 0);
    await t.pump();
    await save(t, 'editor');
    await t.tap(find.byTooltip('Draw'));
    await t.pump();
    await t.dragFrom(centre - const Offset(100, 100), const Offset(200, 0));
    await t.pump();
    await t.dragFrom(centre - const Offset(100, 0), const Offset(200, 0));
    await t.pump();
    await t.tap(find.byTooltip('Undo'));
    await t.pump();
    await t.tap(find.byTooltip('Send'));
    for (var i = 0; i < 40 && result == null; i++) {
      await settle(t);
    }
    final file = result!;
    expect(file.mimeType, 'image/jpeg');
    // Ein Viertel des Bilds, hochkant.
    expect(file.width, closeTo(150, 25));
    expect(file.height, closeTo(200, 25));
    final out = img.decodeJpg(file.bytes)!;
    expect((out.width, out.height), (file.width, file.height));
    bool red(Color? c) => c!.r > 0.7 && c.b < 0.5;
    final column = [for (var y = 0; y < out.height; y++) at(out, out.width ~/ 2, y)];
    expect(column.where(red), isNotEmpty, reason: 'der erste Strich ist im Bild');
    expect(column.skip(out.height * 45 ~/ 100).take(out.height ~/ 10).where(red), isEmpty,
        reason: 'der zweite ist zurückgenommen');
  });
}

class _Files implements DatabaseApi {
  _Files(this.files);
  final Map<String, Uint8List> files;
  @override
  int get maxFileSize => 1 << 20;
  @override
  Future<Uint8List?> getFile(Uri mxcUri) async => files['$mxcUri'];
  @override
  dynamic noSuchMethod(Invocation i) => null;
}
