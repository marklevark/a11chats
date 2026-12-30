import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:a11chats/chats/composer.dart';
import 'package:a11chats/chats/link_preview.dart';
import 'package:a11chats/chats/links.dart';
import 'package:a11chats/core/account.dart';
import 'package:a11chats/core/link_draft.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart' hide Visibility;
import 'package:shared_preferences/shared_preferences.dart';
// ignore: implementation_imports
import 'package:vodozemac/src/generated/frb_generated.dart';

/// Ordner für Bilder zum Ansehen, sonst entstehen keine.
final _shots = Platform.environment['A11_SHOTS'];

void main() {
  setUpAll(() => RustLib.initMock(api: _Crypto()));
  tearDown(() => LinkWatcher.load = loadLink);

  group('Seite lesen', () {
    final base = Uri.parse('https://example.org/a/b');

    test('Titel, Text und Bild, egal in welcher Schreibweise', () {
      final p = readPage('''<html><head><title>Fallback</title>
          <META content='Kaffee &amp; Kuchen > Tee' property="og:title">
          <meta name=description content="Zeile 1
          Zeile 2"><meta property="og:image" content="/bild.jpg?a=1&amp;b=2"><meta property=og:type content=video.other>
          <link rel="apple-touch-icon" href="icon.png"></head>''', base);
      expect((p.title, p.text, p.video), ('Kaffee & Kuchen > Tee', 'Zeile 1 Zeile 2', true));
      expect(p.images.map((u) => '$u'), ['https://example.org/bild.jpg?a=1&b=2', 'https://example.org/a/icon.png']);
    });

    test('Ohne Angaben bleibt der Seitentitel, Langes wird gekürzt', () {
      final p = readPage('<title>\n Nur &uuml;ber mich </title><meta name="description" content="${'x' * 500}">', base);
      expect(p.title, 'Nur über mich');
      expect(p.text, '${'x' * 300}…');
      expect(p.images, isEmpty);
      expect(readPage('<title>kaputt', base).title, isEmpty);
    });

    test('Satzzeichen am Ende gehören nicht zum antippbaren Link', () {
      String all(List<InlineSpan> spans) => [
            for (final s in spans)
              s is WidgetSpan ? '[${((s.child as InkWell).child! as Text).data}]' : (s as TextSpan).text,
          ].join();
      expect(all(linkSpans('Siehe https://example.org/a. Oder (https://example.org/b), https://example.org/c?', null)),
          'Siehe [https://example.org/a]. Oder ([https://example.org/b]), [https://example.org/c]?');
    });

    List<String> found(String s) => [for (final l in tappable(s)) '${l.shown} > ${l.uri}'];

    test('Links ohne https:// sind antippbar, ähnliche Texte nicht', () {
      expect(found('Schau auf www.example.org. Oder example.com/a?b=1, (example.de)! Und youtu.be/abc'), [
        'www.example.org > https://www.example.org',
        'example.com/a?b=1 > https://example.com/a?b=1',
        'example.de > https://example.de',
        'youtu.be/abc > https://youtu.be/abc',
      ]);
      expect(found('https://example.org/www.example.com/0170-0000000'), hasLength(1));
      for (final s in [
        'foto.jpg', 'z.B. so', 'Ja.so ist es',
        'Bin da.es regnet', 'example.deutsch', 'ftp://example.org/a', 'main.dart', 'max_example.com',
      ]) {
        expect(found(s), isEmpty, reason: s);
      }
    });

    test('E-Mail-Adressen sind als Ganzes antippbar', () {
      for (final s in ['anna@example.org', 'max.muster+chat@mail.example.org', 'max.de@example.org', 'A_B-1@Example.berlin', '01700000000@example.org']) {
        for (final (before, after) in [('', ''), ('Mail: ', '.'), ('(', ')'), ('<', '>'), ('mailto:', ', danke')]) {
          expect(found('$before$s$after'), ['$s > mailto:$s'], reason: '$before$s$after');
        }
      }
      expect(found('anna@example.org, example.org, 0170 0000000'), hasLength(3));
      for (final s in ['@anna', 'anna@home', 'anna@', '@example.org', 'anna@@example.org', 'ftp://anna@example.org']) {
        expect(found(s), isEmpty, reason: s);
      }
    });

    test('Telefonnummern in üblichen Schreibweisen', () {
      for (final (s, uri) in [
        ('+491700000000', '+491700000000'),
        ('+49 170 0000000', '+491700000000'),
        ('+49 (0)170 / 000 00-00', '+491700000000'),
        ('+49 (0) 170 0000000', '+491700000000'),
        ('0049 170 0000000', '00491700000000'),
        ('0170 0000000', '01700000000'),
        ('0170/0000000', '01700000000'),
        ('0170 - 0000000', '01700000000'),
        ('(030) 000000-12', '03000000012'),
        ('030 00 00 00 00', '03000000000'),
        ('+33 1.00.00.00.00', '+33100000000'),
        ('+1 (202) 555-0123', '+12025550123'),
        ('(202) 555-0123', '2025550123'),
        ('202-555-0123', '2025550123'),
      ]) {
        for (final (before, after) in [('', ''), ('Tel.:', '.'), ('Ruf an: ', ', danke'), ('(', ')'), ('Neu\n', '\n5 Leute'), ('', ' Anna')]) {
          expect(found('$before$s$after'), ['$s > tel:$uri'], reason: '$before$s$after');
        }
      }
      expect(found('0170 0000000 5 Leute'), ['0170 0000000 > tel:01700000000']);
      expect(found('0170 0000000, 0171 0000000'), hasLength(2));
    });

    test('Andere Zahlen sind keine Telefonnummern', () {
      for (final s in [
        '01.02.2026', '01.02.2026 14:30', '01/02/2026 14:30', '01-02-2026 1400', '2026-01-02', '08:00-09:30', '0800-1700',
        '3.0123456789', 'DE02 0123 0456 0789 0123 00', 'DE02012304560789012300', '00340434161094042557', '4111 0111 0111 0111',
        '1.000.000.000', 'Code 012345', '302-1234567-1234567', 'AB-0123456789', '1735560000000', '192.168.001.001',
      ]) {
        expect(found(s), isEmpty, reason: s);
      }
    });

    test('Lange Texte ohne Leerzeichen halten den Chat nicht auf', () {
      final time = Stopwatch()..start();
      for (final part in ['a', 'a.', '0', '01', '0-', '1-', '+1', 'www.', '(0', '030 ', 'a-', 'a@', 'a@a.', 'a_']) {
        tappable(part * (20000 ~/ part.length)).length;
      }
      expect(time.elapsedMilliseconds, lessThan(3000));
      expect(found('${'あ' * 100}https://example.org/a'), ['https://example.org/a > https://example.org/a']);
    });

    testWidgets('Antippen öffnet Telefon-App, Browser und Mail-App', (t) async {
      final opened = <Object?>[];
      const channel = MethodChannel('plugins.flutter.io/url_launcher');
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (c) async {
        opened.add((c.arguments as Map)['url']);
        return true;
      });
      addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
      await t.pumpWidget(MaterialApp(
          home: Material(child: Text.rich(TextSpan(children: linkSpans('Ruf +49 (0)170 0000000 an, sonst example.org oder anna@example.org', null))))));
      await t.tap(find.text('+49 (0)170 0000000'));
      await t.tap(find.text('example.org'));
      await t.tap(find.text('anna@example.org'));
      await t.pump();
      expect(opened, ['tel:+491700000000', 'https://example.org', 'mailto:anna@example.org']);
    });

    test('Adressen im eigenen Netz bleiben tabu', () {
      for (final u in [
        'http://192.168.1.1/', 'http://10.0.0.5/', 'http://127.0.0.1/', 'http://172.20.0.1/', 'http://100.100.1.1/',
        'http://169.254.1.1/', 'http://127.1/', 'http://[::1]/', 'http://localhost/', 'http://router/', 'http://nas.local/',
        'https://name:geheim@example.org/', 'ftp://example.org/',
      ]) {
        expect(isPublic(Uri.parse(u)), isFalse, reason: u);
      }
      expect(isPublic(Uri.parse('https://example.org')) && isPublic(Uri.parse('http://8.8.8.8/')), isTrue);
    });

    test('Satzzeichen nach dem Link gehören nicht dazu', () {
      expect(firstLink('Schau: https://example.org/a.html. Und https://b.org'), 'https://example.org/a.html');
      expect(firstLink('(https://example.org/a)!'), 'https://example.org/a');
      expect(firstLink('kein Link'), isNull);
    });
  });

  group('Laden', () {
    const html = {'content-type': 'text/html; charset=utf-8'};
    final picture = img.encodePng(img.Image(width: 1600, height: 800, numChannels: 4));

    test('Folgt Weiterleitungen und verkleinert das Bild zu JPEG', () async {
      final asked = <String>[];
      final d = await loadLink('https://kurz.example/x', client: MockClient((r) async {
        asked.add('${r.url}');
        return switch (r.url.path) {
          '/x' => http.Response('', 301, headers: {'location': 'https://example.org/seite'}),
          '/seite' => http.Response.bytes(utf8.encode('<head><meta property="og:title" content="Grüße"><meta property="og:image" content="/b.png"></head>'), 200, headers: html),
          _ => http.Response.bytes(picture, 200, headers: {'content-type': 'image/png'}),
        };
      }));
      expect(asked, ['https://kurz.example/x', 'https://example.org/seite', 'https://example.org/b.png']);
      expect((d!.url, d.title), ('https://kurz.example/x', 'Grüße'));
      expect((d.image!.width, d.image!.height, d.image!.mimeType), (800, 400, 'image/jpeg'));
      final p = img.decodeJpg(d.image!.bytes)!.getPixel(10, 10);
      expect(p.r, greaterThan(250), reason: 'Durchsichtiges wird weiß, nicht schwarz');
    });

    test('Eine Weiterleitung ins eigene Netz wird nicht verfolgt', () async {
      var asked = 0;
      final d = await loadLink('https://example.org/x', client: MockClient((r) async {
        asked++;
        return http.Response('', 302, headers: {'location': 'http://192.168.1.1/'});
      }));
      expect((d, asked), (null, 1));
    });

    test('Fehler, fremde Dateien und leere Seiten ergeben keine Vorschau, ein kaputtes Bild nur keins', () async {
      Future<LinkDraft?> of(http.Response r) => loadLink('https://example.org/x',
          client: MockClient((q) async => q.url.path == '/x' ? r : http.Response('kein Bild', 200)));
      expect(await of(http.Response('<title>Gesperrt</title>', 403, headers: html)), isNull);
      expect(await of(http.Response('%PDF', 200, headers: {'content-type': 'application/pdf'})), isNull);
      expect(await of(http.Response('<p>leer</p>', 200, headers: html)), isNull);
      final d = await of(http.Response('<meta property="og:description" content="Text"><meta property="og:image" content="/b">', 200, headers: html));
      expect((d!.title, d.text, d.image), ('example.org', 'Text', null));
    });
  });

  late _Server server;
  late Client client;
  late Room room;
  late AccountService account;
  late Timeline timeline;

  Future<void> start() async {
    SharedPreferences.setMockInitialValues({});
    server = _Server();
    client = Client('test',
        database: _Database(),
        httpClient: MockClient(server.answer),
        nativeImplementations: NativeImplementationsIsolate(compute))
      ..userID = UserId('@me:example.org')
      ..homeserver = Uri.parse('https://example.org')
      ..accessToken = 'token';
    room = Room(id: RoomId('!r:example.org'), client: client, membership: Membership.join);
    client.rooms.add(room);
    account = AccountService(client, await SharedPreferences.getInstance());
    timeline = await room.getTimeline();
  }

  const link = 'https://example.org/a';
  final jpg = img.encodeJpg(img.Image(width: 400, height: 200)..clear(img.ColorRgb8(20, 120, 140)));
  LinkDraft draft() => LinkDraft(link,
      title: 'Rezept für Apfelkuchen',
      text: 'Saftig und in einer Stunde fertig',
      image: MatrixImageFile(bytes: jpg, name: 'link.jpg', mimeType: 'image/jpeg', width: 400, height: 200));
  Map<String, dynamic> text(String s) => {'msgtype': 'm.text', 'body': s};
  Map<Object?, Object?> only(Map<Object?, Object?> body) => (body[previewKey]! as List).single as Map;

  test('Die Nachricht wartet auf die Vorschau, steht schon im Chat und wird nicht überholt', () async {
    await start();
    final loading = Completer<LinkDraft?>();
    final a = account.outbox.message(room, text('Hier: $link'), link: loading.future);
    final b = account.outbox.message(room, text('Lecker, oder?'));
    await pumpEventQueue();
    expect(server.sent, isEmpty);
    expect(timeline.events.map((e) => e.text), containsAll(['Hier: $link', 'Lecker, oder?']));
    expect(account.outbox.busy, isTrue);
    loading.complete(draft());
    expect(await Future.wait([a, b]), [true, true]);
    expect(server.sent.map((s) => s['body']), ['Hier: $link', 'Lecker, oder?']);
    final p = only(server.sent.first);
    expect(p, allOf(containsPair('matched_url', link), containsPair('og:title', 'Rezept für Apfelkuchen'),
        containsPair('og:image:width', 400), containsPair('og:image:type', 'image/jpeg')));
    expect((p['beeper:image:encryption'] as Map)['url'], startsWith('mxc://'));
    expect(p.containsKey('og:image'), isFalse, reason: 'das Bild liegt nur verschlüsselt auf dem Server');
    expect(LinkPreview.of(timeline.events.firstWhere((e) => e.text.startsWith('Hier')))?.title, 'Rezept für Apfelkuchen');
    expect(server.sent.last.containsKey(previewKey), isFalse);
    expect(account.outbox.busy, isFalse);
  });

  test('Ohne Vorschau oder Bild geht die Nachricht trotzdem raus', () async {
    await start();
    expect(await account.outbox.message(room, text(link), link: Future.value()), isTrue);
    expect(server.sent.single.containsKey(previewKey), isFalse);
    server.refuseUpload = true;
    final d = draft();
    expect(await account.outbox.message(room, text(link), link: Future.value(d)), isTrue);
    expect(only(server.sent.last).keys, isNot(contains('beeper:image:encryption')));
    server.refuseUpload = false;
    await account.outbox.message(room, text(link), link: Future.value(d));
    await account.outbox.message(room, text(link), link: Future.value(d));
    expect(only(server.sent.last)['beeper:image:encryption'], isNotNull);
    expect(server.uploads, 2, reason: 'nach dem Fehler noch einmal, danach nicht mehr');
  });

  test('Eine Antwort bleibt eine Antwort', () async {
    await start();
    await account.outbox.message(room, text(link), inReplyTo: _event(room, r'$q', text('Na?')), link: Future.value(draft()));
    expect(((server.sent.single['m.relates_to'] as Map)['m.in_reply_to'] as Map)['event_id'], r'$q');
    expect(only(server.sent.single)['matched_url'], link);
  });

  test('Beim Weiterleiten und Ändern bleibt nur, was noch zum Text passt', () {
    final content = {previewKey: [draft().content(), 'kaputt', <String, Object?>{}]};
    expect(keptPreviews(content, 'neu $link'), hasLength(1));
    expect(keptPreviews(content, 'ohne'), isNull);
    expect(keptPreviews({}, link), isNull);
  });

  group('Eingabe', () {
    final shot = GlobalKey();
    late TextEditingController input;
    late List<String> asked;

    Future<void> wait(WidgetTester t) async {
      for (var i = 0; i < 8; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> open(WidgetTester t, {Event? edit, String start = ''}) async {
      t.view
        ..physicalSize = const Size(800, 500)
        ..devicePixelRatio = 2;
      addTearDown(t.view.reset);
      input = TextEditingController(text: start);
      await t.pumpWidget(RepaintBoundary(
          key: shot,
          child: MaterialApp(
              debugShowCheckedModeBanner: false,
              home: Scaffold(
                  backgroundColor: Colors.blueGrey.shade100,
                  body: Align(
                      alignment: Alignment.bottomCenter,
                      child: Composer(
                          account: account,
                          room: room,
                          input: input,
                          focus: FocusNode(),
                          reply: null,
                          edit: edit,
                          onDone: () {}))))));
    }

    setUp(() {
      asked = [];
      LinkWatcher.load = (u) async {
        asked.add(u);
        return draft();
      };
    });

    testWidgets('Die Vorschau steht über dem Text und geht mit', (t) async {
      await t.runAsync(start);
      await open(t);
      for (final s in ['https://exa', 'https://example.o', link, '$link !']) {
        await t.enterText(find.byType(TextField), s);
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(asked, isEmpty, reason: 'nicht bei jedem Buchstaben');
      await wait(t);
      expect(asked, [link]);
      expect(find.text('Rezept für Apfelkuchen'), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
      if (_shots != null) {
        await t.runAsync(() async {
          await precacheImage(MemoryImage(jpg), shot.currentContext!);
          final image = await (shot.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$_shots/link_composer.png').writeAsBytesSync(png!.buffer.asUint8List());
        });
      }
      await t.tap(find.byIcon(Icons.send_rounded));
      await wait(t);
      expect(only(server.sent.single)['og:title'], 'Rezept für Apfelkuchen');
      expect(find.text('Rezept für Apfelkuchen'), findsNothing);
      expect(input.text, isEmpty);
    });

    testWidgets('Sofort gesendet kommt sie trotzdem mit, geschlossen nicht', (t) async {
      await t.runAsync(start);
      await open(t);
      await t.enterText(find.byType(TextField), link);
      await t.pump();
      await t.tap(find.byIcon(Icons.send_rounded));
      await wait(t);
      expect(only(server.sent.single)['matched_url'], link);

      await t.enterText(find.byType(TextField), link);
      await wait(t);
      await t.tap(find.byTooltip('Send without preview'));
      await wait(t);
      expect(find.text('Rezept für Apfelkuchen'), findsNothing);
      await t.enterText(find.byType(TextField), '$link ohne');
      await wait(t);
      expect(find.text('Rezept für Apfelkuchen'), findsNothing, reason: 'bleibt beim Weiterschreiben zu');
      await t.tap(find.byIcon(Icons.send_rounded));
      await wait(t);
      expect(server.sent.last['body'], '$link ohne');
      expect(server.sent.last.containsKey(previewKey), isFalse);
      expect(asked, [link, link]);
    });

    testWidgets('Beim Bearbeiten bleibt die alte Vorschau, ohne die Seite neu zu laden', (t) async {
      await t.runAsync(start);
      final e = _event(room, r'$e', {...text(link), previewKey: [LinkDraft(link, title: 'Alt').content()]});
      await open(t, start: link);
      await open(t, edit: e, start: link);
      await wait(t);
      expect(find.text('Alt'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'Neu: $link');
      await wait(t);
      await t.tap(find.byIcon(Icons.check));
      await wait(t);
      expect(asked, isEmpty);
      expect(only(server.sent.single['m.new_content'] as Map)['og:title'], 'Alt');
    });
  });
}

Event _event(Room room, String id, Map<String, Object?> content) => Event(
    content: content,
    type: EventTypes.Message,
    eventId: EventId(id),
    senderId: UserId('@me:example.org'),
    originServerTs: DateTime(2026),
    room: room);

class _Server {
  bool refuseUpload = false;
  int uploads = 0;
  final sent = <Map<String, dynamic>>[];

  Future<http.Response> answer(http.Request r) async {
    final path = r.url.path;
    http.Response json(Object body, [int status = 200]) =>
        http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});
    if (path.contains('/upload')) {
      uploads++;
      return refuseUpload ? json({'errcode': 'M_FORBIDDEN', 'error': 'nein'}, 403) : json({'content_uri': 'mxc://example.org/$uploads'});
    }
    if (path.contains('/send/')) {
      sent.add(jsonDecode(r.body) as Map<String, dynamic>);
      return json({'event_id': '\$${sent.length}'});
    }
    if (path.endsWith('/versions')) return json({'versions': ['v1.11']});
    return json(<String, Object>{});
  }
}
class _Crypto extends Fake implements RustLibApi {
  static Uint8List _mix(List<int> a, List<int> b) {
    final out = Uint8List(32);
    for (final (i, x) in [...a, ...b].indexed) {
      out[i % 32] = (out[i % 32] * 31 + x) & 0xFF;
    }
    return out;
  }

  @override
  Uint8List crateBindingsAesCtr({required List<int> input, required List<int> key, required List<int> iv}) {
    final pad = _mix(key, iv);
    return Uint8List.fromList([for (final (i, x) in input.indexed) x ^ pad[i % 32]]);
  }

  @override
  Uint8List crateBindingsSha256({required List<int> input}) => _mix(input, const []);
  @override
  Uint8List crateBindingsHmac({required List<int> key, required List<int> input}) => _mix(key, input);
}
class _Database extends Fake implements DatabaseApi {
  final files = <String, Uint8List>{};
  @override
  int get maxFileSize => 1 << 20;
  @override
  Future<Uint8List?> getFile(Uri mxcUri) async => files['$mxcUri'];
  @override
  Future<void> storeFile(Uri mxcUri, Uint8List bytes, int time) async => files['$mxcUri'] = bytes;
  @override
  Future<bool> deleteFile(Uri mxcUri) async => files.remove('$mxcUri') != null;
  @override
  Future<void> transaction(Future<void> Function() action) => action();
  @override
  Future<List<Event>> getEventList(Room room, {int start = 0, bool onlySending = false, int? limit}) async => [];
  @override
  Future<User?> getUser(UserId userId, Room room) async => null;
  @override
  Future<List<Event>> getUnimportantRoomEventStatesForRoom(List<String> events, Room room) async => [];
  @override
  dynamic noSuchMethod(Invocation i) => Future<void>.value();
}
