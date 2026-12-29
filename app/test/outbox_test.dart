import 'dart:async';
import 'dart:convert';

import 'package:a11chats/chats/chat_page.dart';
import 'package:a11chats/chats/gallery.dart';
import 'package:a11chats/chats/media.dart';
import 'package:a11chats/core/account.dart';
import 'package:a11chats/core/outbox.dart';
import 'package:a11chats/theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart' hide Visibility;
import 'package:shared_preferences/shared_preferences.dart';

/// Der Versand läuft hier durch das echte SDK, nur Server und Datenbank sind nachgestellt.
void main() {
  setUpAll(initializeDateFormatting);

  late _Server server;
  late Client client;
  late Room room;
  late Outbox outbox;
  late Timeline timeline;

  Future<void> start({Duration timeout = const Duration(minutes: 1)}) async {
    server = _Server();
    client = Client('test',
        database: _Database(),
        httpClient: MockClient(server.answer),
        sendTimelineEventTimeout: timeout,
        nativeImplementations: NativeImplementationsIsolate(compute))
      ..userID = UserId('@me:example.org')
      ..homeserver = Uri.parse('https://example.org')
      ..accessToken = 'token';
    room = Room(id: RoomId('!r:example.org'), client: client, membership: Membership.join);
    client.rooms.add(room);
    outbox = Outbox(client);
    timeline = await room.getTimeline();
  }

  final photo = img.encodeJpg(img.Image(width: 40, height: 20));
  MatrixFile file(String name) => MatrixFile.fromMimeType(bytes: photo, name: name);
  List<String> shown() => [for (final e in timeline.events.reversed) '${e.content['filename'] ?? e.text} ${e.status.name}'];

  test('Alle Bilder stehen sofort im Chat und gehen nacheinander raus, der Text zuletzt', () async {
    await start();
    server.gate = Completer();
    final all = [for (final n in ['1.jpg', '2.jpg', '3.jpg']) outbox.file(room, file(n)), outbox.text(room, 'Dazu')];
    await Future.wait([for (final m in all) m.shown]);
    await pumpEventQueue();
    expect(shown(), ['1.jpg sending', '2.jpg sending', '3.jpg sending', 'Dazu sending']);
    expect(timeline.events.last.infoMap, containsPair('w', 40));
    expect((await loadAttachment(timeline.events.last)).bytes, photo, reason: 'schon vor dem Hochladen zu sehen');
    expect(outbox.busy, isTrue);

    server.gate!.complete();
    expect(await Future.wait([for (final m in all) m.sent]), everyElement(isTrue));
    expect(server.sent, ['1.jpg', '2.jpg', '3.jpg', 'Dazu']);
    expect(server.most, 1, reason: 'nie zwei Dateien zugleich');
    expect(shown(), ['1.jpg sent', '2.jpg sent', '3.jpg sent', 'Dazu sent']);
    expect(outbox.busy, isFalse);
    expect(room.sendingQueueEventsByTxId, isEmpty);
  });

  test('Ein anderer Chat wartet nicht mit', () async {
    await start();
    final other = Room(id: RoomId('!o:example.org'), client: client, membership: Membership.join);
    client.rooms.add(other);
    server.gate = Completer();
    final slow = outbox.file(room, file('1.jpg'));
    expect(await outbox.text(other, 'Hallo').sent, isTrue);
    expect(server.sent, ['Hallo']);
    server.gate!.complete();
    expect(await slow.sent, isTrue);
  });

  test('Scheitert eins, gehen die anderen trotzdem raus, und es lässt sich erneut senden', () async {
    await start();
    server.refuse = '2.jpg';
    final all = [for (final n in ['1.jpg', '2.jpg', '3.jpg']) outbox.file(room, file(n))];
    expect(await Future.wait([for (final m in all) m.sent]), [true, false, true]);
    expect(shown(), ['1.jpg sent', '2.jpg error', '3.jpg sent']);
    server.refuse = null;
    await timeline.events[1].sendAgain();
    expect(server.sent, ['1.jpg', '3.jpg', '2.jpg']);
  });

  test('Langes Warten in der Schlange gilt nicht als gescheitert', () async {
    await start(timeout: const Duration(milliseconds: 50));
    server.gate = Completer();
    final all = [outbox.file(room, file('1.jpg')), outbox.file(room, file('2.jpg'))];
    await Future.wait([for (final m in all) m.shown]);
    await Future<void>.delayed(const Duration(milliseconds: 150));
    // So liest das SDK die Nachricht, wenn man den Chat neu öffnet.
    final again = Event.fromJson(timeline.events.first.toJson(), room);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(again.status, EventStatus.sending);
    expect(shown(), ['1.jpg sending', '2.jpg sending']);
    server.gate!.complete();
    expect(await Future.wait([for (final m in all) m.sent]), [true, true]);
  });

  test('Nach dem Abmelden geht nichts mehr raus', () async {
    await start();
    server.gate = Completer();
    final all = [outbox.file(room, file('1.jpg')), outbox.file(room, file('2.jpg'))];
    await Future.wait([for (final m in all) m.shown]);
    outbox.clear();
    server.gate!.complete();
    expect(await all.last.sent, isFalse);
    expect(server.sent, isNot(contains('2.jpg')));
  });

  test('Fehlt die Datei eines gescheiterten Bilds, bleibt die Nachricht trotzdem stehen', () async {
    await start();
    server.refuse = '1.jpg';
    await outbox.file(room, file('1.jpg')).sent;
    (client.database as _Database).files.clear();
    await expectLater(loadAttachment(timeline.events.single), throwsStateError);
    expect(shown(), ['1.jpg error']);
  });

  test('Anhänge im Speicher: zuletzt Gebrauchtes bleibt, die Größe zählt', () async {
    final cache = RecentFiles(count: 3, bytes: 100);
    var loads = 0;
    Future<MatrixFile> get(String key, int size) => cache.get(key, () async {
          loads++;
          return MatrixFile(bytes: Uint8List(size), name: key);
        });
    await get('a', 40);
    await get('b', 40);
    await get('a', 40);
    expect(loads, 2);
    await get('c', 40);
    expect(cache.keys, ['a', 'c'], reason: 'b wurde am längsten nicht gebraucht');
    await get('groß', 500);
    expect(cache.keys, ['groß']);
    for (final k in ['d', 'e', 'f', 'g']) {
      await get(k, 1);
    }
    expect(cache.keys, ['e', 'f', 'g']);
    await expectLater(cache.get('kaputt', () async => throw StateError('weg')), throwsStateError);
    expect(cache.keys, isNot(contains('kaputt')));
  });

  test('Die Größe berücksichtigt, wie die Kamera gehalten wurde', () async {
    expect(await imageSize(photo), {'w': 40, 'h': 20});
    final turned = img.Image(width: 40, height: 20)..exif.imageIfd.orientation = 6;
    expect(await imageSize(img.encodeJpg(turned)), {'w': 20, 'h': 40});
    expect(await imageSize(utf8.encode('kein Bild')), isEmpty);
  });

  testWidgets('Während des Sendens ist das Bild zu sehen, nicht sein Dateiname', (t) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    late AccountService account;
    late Outgoing m;
    Future<void> wait() async {
      for (var i = 0; i < 6; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    await t.runAsync(() async {
      await start();
      account = AccountService(client, prefs);
      server.gate = Completer();
    });
    await t.pumpWidget(MaterialApp(home: ChatPage(rooms: [room], account: account, theme: ThemeSettings(prefs))));
    await wait();
    await t.runAsync(() => (m = account.outbox.file(room, file('urlaub.jpg'))).shown);
    await wait();
    expect(find.byType(MediaFrame), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    expect(find.textContaining('urlaub.jpg'), findsNothing);
    expect(find.byIcon(Icons.schedule), findsOneWidget);
    // Der Chat bleibt bedienbar und lässt sich verlassen.
    await t.enterText(find.byType(TextField), 'Noch etwas');
    await t.pumpWidget(const SizedBox());
    server.gate!.complete();
    expect(await t.runAsync(() => m.sent), isTrue);
    expect(server.sent, ['urlaub.jpg']);
    account.imports.dispose();
    await t.pump(const Duration(minutes: 1));
  });
}

class _Server {
  /// Hält das Hochladen an.
  Completer<void>? gate;

  /// Diese Datei lehnt der Server ab.
  String? refuse;
  final sent = <String>[];
  int most = 0, _now = 0;

  Future<http.Response> answer(http.Request r) async {
    final path = r.url.path;
    http.Response json(Object body, [int status = 200]) =>
        http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});
    if (path.contains('/upload')) {
      _now++;
      if (_now > most) most = _now;
      await gate?.future;
      _now--;
      final name = r.url.queryParameters['filename'];
      return name == refuse
          ? json({'errcode': 'M_FORBIDDEN', 'error': 'nein'}, 403)
          : json({'content_uri': 'mxc://example.org/$name'});
    }
    if (path.contains('/send/')) {
      final body = jsonDecode(r.body) as Map;
      sent.add('${body['filename'] ?? body['body']}');
      return json({'event_id': '\$${sent.length}'});
    }
    if (path.endsWith('/versions')) return json({'versions': ['v1.11']});
    return json(<String, Object>{});
  }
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
