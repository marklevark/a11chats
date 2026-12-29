import 'dart:convert';

import 'package:a11chats/chats/bubble.dart';
import 'package:a11chats/chats/place_card.dart';
import 'package:a11chats/core/format.dart';
import 'package:a11chats/core/place.dart';
import 'package:a11chats/theme.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart' hide Device;
// ignore: implementation_imports
import 'package:matrix/src/models/timeline_chunk.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Ein durchsichtiger Bildpunkt.
final pixel = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==');

class _Database extends Fake implements DatabaseApi {
  final files = <Uri, Uint8List>{};
  @override
  Future<Uint8List?> getFile(Uri mxcUri) async => files[mxcUri];
  @override
  Future<void> storeFile(Uri mxcUri, Uint8List bytes, int time) async => files[mxcUri] = bytes;
}

void main() {
  late _Database db;
  late Room room;
  late List<http.Request> asked;
  setUpAll(initializeDateFormatting);
  setUp(() {
    db = _Database();
    room = Room(
        id: RoomId('!a:example.org'), client: Client('test', database: db)..userID = UserId('@me:example.org'));
    // ignore: invalid_use_of_internal_member
    room.setState(StrippedStateEvent(
        type: 'm.bridge',
        content: {'bridgebot': '@whatsappbot:example.org'},
        senderId: UserId('@whatsappbot:example.org'),
        stateKey: 'x'));
    asked = [];
    MapTiles.clear();
    MapTiles.client = MockClient((r) async {
      asked.add(r);
      return http.Response.bytes(pixel, 200);
    });
  });

  Event event(Map<String, Object?> content) => Event(
      content: content,
      type: EventTypes.Message,
      eventId: EventId(r'$1'),
      senderId: UserId('@whatsapp_1:example.org'),
      status: EventStatus.synced,
      originServerTs: DateTime(2026, 12, 29, 12),
      room: room);
  Event location(String body, {String geo = 'geo:52.516300,13.377700', String? about}) => event({
        'msgtype': 'm.location',
        'body': body,
        'geo_uri': geo,
        if (about != null) 'org.matrix.msc3488.location': {'uri': geo, 'description': about},
      });

  test('Aus den Texten der Bridges bleiben nur Name und Adresse', () {
    void check(Event e, String name, String address, {bool live = false}) {
      final p = Place.of(e)!;
      expect((p.name, p.address, p.live, p.point), (name, address, live, (lat: 52.5163, lon: 13.3777)));
    }

    const link = 'https://maps.google.com/?q=52.516300,13.377700';
    check(location('Location: Brandenburger Tor\nPariser Platz, Berlin\n$link'), 'Brandenburger Tor', 'Pariser Platz, Berlin');
    check(location('Location: 52.5163° N 13.3777° E\n\n$link'), '', '');
    check(
        location('Live location: 52.5163° N 13.3777° E\n$link\nBin gleich da\n\n'
            'Live updates are only visible in the WhatsApp app.'),
        'Bin gleich da',
        '',
        live: true);
    check(location('Location: 52.5163° N, 13.3777° E\n$link', about: 'Location'), '', '');
    check(location('Café Eins: Hauptstr. 1 (52.5163° N, 13.3777° E)\n$link', about: 'Café Eins'), 'Café Eins', 'Hauptstr. 1');
    const telegram = 'Live Location (see your Telegram client for live updates)';
    check(location('$telegram: 52.5163° N, 13.3777° E\n$link', about: telegram), '', '', live: true);
    check(location('Live location sharing started\n\nYou can see the location in the Messenger app'), '', '', live: true);
    check(location('Location'), '', '');
    check(location('Standort'), 'Standort', '');
  });

  test('Ohne Position bleibt der Hinweis auf den Live-Standort', () {
    final e = event({
      'msgtype': 'm.notice',
      'body': 'Started sharing live location: Unterwegs\n\nUse the WhatsApp app to see the location.'
    });
    final p = Place.of(e)!;
    expect((p.point, p.name, p.live), (null, 'Unterwegs', true));
    expect(Place.of(event({'msgtype': 'm.text', 'body': 'Started sharing live location\n\nUse the WhatsApp app'})), isNull);
    expect(preview(location('Live location: x')), 'Live location');
    expect(preview(location('Location: x')), 'Location');
  });

  test('Koordinaten: auch mit Zusätzen, nie unmögliche', () {
    expect(parseGeo('geo:-33.8568,151.2153;u=35'), (lat: -33.8568, lon: 151.2153));
    expect(parseGeo('geo:1,2'), (lat: 1.0, lon: 2.0));
    expect(parseGeo('geo:messenger://location_share?lat=1.5&long=-2.5'), (lat: 1.5, lon: -2.5));
    for (final bad in ['', 'geo:', 'geo:91,0', 'geo:0,181', 'geo:a,b', 'https://example.org']) {
      expect(parseGeo(bad), isNull, reason: bad);
    }
    // Mehr als zwei Zahlen lehnen die Bridges ab.
    expect(placeContent((lat: 52.51631234, lon: -0.00000012), 'Ort')['geo_uri'], 'geo:52.516312,-0.000000');
    expect('${mapsUri((lat: 1, lon: 2), 'Haus (hinten) & Hof')}',
        'geo:1.000000,2.000000?q=1.000000,2.000000(Haus%20%20hinten%20%20%26%20Hof)');
  });

  test('Die Kartenbilder decken den Ausschnitt lückenlos ab', () {
    for (final p in [(lat: 52.5163, lon: 13.3777), (lat: -33.8568, lon: 151.2153), (lat: 0.0, lon: 180.0)]) {
      final tiles = tilesAround(p, zoom: 15, size: 170, width: 320, height: 150);
      expect(tiles.map((t) => t.left).reduce((a, b) => a < b ? a : b), lessThanOrEqualTo(-160));
      expect(tiles.map((t) => t.left + 170).reduce((a, b) => a > b ? a : b), greaterThanOrEqualTo(160));
      expect(tiles.map((t) => t.top).reduce((a, b) => a < b ? a : b), lessThanOrEqualTo(-75));
      expect(tiles.map((t) => t.top + 170).reduce((a, b) => a > b ? a : b), greaterThanOrEqualTo(75));
      expect(tiles.length, lessThanOrEqualTo(6));
      expect(tiles.every((t) => t.x >= 0 && t.x < 1 << 15), isTrue);
    }
    // Das Brandenburger Tor liegt auf diesem Bild.
    final mid = tilesAround((lat: 52.5163, lon: 13.3777), zoom: 15, size: 256, width: 1, height: 1);
    expect((mid.first.x, mid.first.y), (17601, 10746));
  });

  Future<void> show(WidgetTester t, Event e, {VoidCallback? onLive, double width = 400}) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    t.view
      ..physicalSize = Size(width, 800)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final timeline = Timeline(room: room, chunk: TimelineChunk(events: [e]));
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: MessageBubble(
                event: e,
                timeline: timeline,
                receipts: ReadReceipts(timeline),
                theme: ThemeSettings(prefs),
                first: true,
                showName: false,
                onLive: onLive,
                onReply: null,
                onActions: () {},
                onOpen: () {},
                onReact: (_, _) {}))));
    await t.pumpAndSettle();
  }

  testWidgets('Ein Standort steht als Karte im Chat und lädt seine Bilder nur einmal', (t) async {
    final e = location('Location: Brandenburger Tor\nPariser Platz\nhttps://maps.google.com/?q=1,2');
    await show(t, e);
    expect(find.text('Brandenburger Tor'), findsOneWidget);
    expect(find.text('Pariser Platz'), findsOneWidget);
    expect(find.text('© OpenStreetMap'), findsOneWidget);
    expect(find.textContaining('maps.google'), findsNothing);
    expect(asked, isNotEmpty);
    for (final r in asked) {
      expect(r.url.host, 'tile.openstreetmap.org');
      expect(r.headers['User-Agent'], startsWith('A11Chats '));
      expect(r.headers.keys.map((k) => k.toLowerCase()), isNot(contains('referer')));
    }
    final before = asked.length;
    MapTiles.clear();
    await t.pumpWidget(const SizedBox());
    await show(t, e);
    expect(asked.length, before);
    // Auch auf schmalen Geräten passt alles hinein.
    await show(t, e, width: 260);
    expect(t.takeException(), isNull);
  });

  testWidgets('Ein Live-Standort führt in die Original-App', (t) async {
    var opened = 0;
    await show(t, location('Live location: 1.0000° N 2.0000° E'), onLive: () => opened++);
    expect(find.text('Live location'), findsOneWidget);
    await t.tap(find.text('View in WhatsApp'));
    expect(opened, 1);
    await show(t, location('Location: Hier'), onLive: () {});
    expect(find.text('View in WhatsApp'), findsNothing);
  });

  testWidgets('Eine Absage des Kartendienstes wird nicht aufgehoben', (t) async {
    MapTiles.client = MockClient((_) async => http.Response.bytes(pixel, 200, headers: {'x-blocked': 'Access denied'}));
    await show(t, location('Location'));
    expect(db.files, isEmpty);
    expect(find.text('Location'), findsOneWidget);
  });

  group('Vor dem Senden', () {
    Future<Point?> Function() open(WidgetTester t, Future<Object?> Function(String method) reply) {
      t.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('a11chats/device'), (c) => reply(c.method));
      return () async {
        Point? got;
        await t.pumpWidget(MaterialApp(
            home: Builder(
                builder: (c) => TextButton(
                    onPressed: () async => got = await showModalBottomSheet<Point>(
                        context: c, builder: (_) => PlaceSheet(client: room.client, to: 'Anna')),
                    child: const Text('auf')))));
        await t.tap(find.text('auf'));
        await t.pumpAndSettle();
        if (find.text('Send').evaluate().isNotEmpty) {
          expect(got, isNull);
          await t.tap(find.text('Send'));
          await t.pumpAndSettle();
        }
        return got;
      };
    }

    testWidgets('zeigt die App Karte und Genauigkeit', (t) async {
      final send = open(t, (m) async => switch (m) {
            'askLocation' => true,
            'location' => {'lat': 52.5, 'lon': 13.4, 'accuracy': 11.2},
            _ => null,
          });
      expect(await send(), (lat: 52.5, lon: 13.4));
    });

    testWidgets('erklärt sie, was fehlt', (t) async {
      final calls = <String>[];
      expect(
          await open(t, (m) async {
            calls.add(m);
            return m == 'askLocation' ? false : null;
          })(),
          isNull);
      expect(find.text('Please allow access to your location.'), findsOneWidget);
      expect(find.text('Send'), findsNothing);
      await t.tap(find.text('Settings'));
      expect(calls, containsAllInOrder(['askLocation', 'openSettings']));
      expect(calls, isNot(contains('location')));

      await t.pumpWidget(const SizedBox());
      await open(t, (m) async => m == 'askLocation' ? true : throw PlatformException(code: 'off'))();
      expect(find.textContaining('turned off'), findsOneWidget);
      expect(find.text('Settings'), findsNothing);
    });
  });
}
