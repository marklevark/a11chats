import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:a11chats/chats/composer.dart';
import 'package:a11chats/chats/media.dart';
import 'package:a11chats/chats/sticker_import.dart';
import 'package:a11chats/chats/stickers.dart';
import 'package:a11chats/core/account.dart';
import 'package:a11chats/core/sticker.dart';
import 'package:a11chats/core/store.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kSecondaryButton;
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

/// Zwei Pixel große WebP-Datei mit durchsichtigen Stellen.
final webp = base64Decode('UklGRh4AAABXRUJQVlA4TBEAAAAvAUAAEA8Q8x/zH4wJiOh/BAA=');

Uint8List png(int w, int h, {bool clear = false}) {
  final i = img.Image(width: w, height: h, numChannels: 4)..clear(img.ColorRgba8(200, 30, 30, 255));
  if (clear) img.fillRect(i, x1: 0, y1: 0, x2: w ~/ 2, y2: h ~/ 2, color: img.ColorRgba8(0, 0, 0, 0), alphaBlend: false);
  return img.encodePng(i);
}

final gif = img.encodeGif(img.Image(width: 8, height: 8));
final jpg = img.encodeJpg(img.Image(width: 1000, height: 500));

void main() {
  setUpAll(() => RustLib.initMock(api: _Crypto()));

  late _Server server;
  late Client client;
  late Room room;
  late AccountService account;
  late Timeline timeline;

  Future<void> start({List<String>? types}) async {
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
    if (types != null) {
      // ignore: invalid_use_of_internal_member
      room.setState(StrippedStateEvent(
          type: 'com.beeper.room_features',
          content: {'file': {for (final t in types) t: <String, Object?>{}}},
          senderId: UserId('@a:example.org'),
          stateKey: ''));
    }
    client.rooms.add(room);
    account = AccountService(client, await SharedPreferences.getInstance());
    await account.store.setKey(Uint8List(32));
    timeline = await room.getTimeline();
  }

  testWidgets('Sticker, GIF und Foto aus der Tastatur werden unterschieden', (t) => t.runAsync(() async {
        expect(await pictureKind(webp), Picture.sticker);
        expect(await pictureKind(gif), Picture.gif);
        expect(await pictureKind(png(300, 300, clear: true)), Picture.sticker);
        expect(await pictureKind(png(300, 600)), Picture.photo, reason: 'Bildschirmfoto aus der Zwischenablage');
        expect(await pictureKind(jpg), Picture.photo);
      }));

  testWidgets('Jeder Sticker hat ein Format und Maße, die alle Netzwerke annehmen', (t) => t.runAsync(() async {
        final kept = await asSticker(webp);
        expect(kept.bytes, webp, reason: 'WebP bleibt unverändert, sonst stünden bewegte still');
        expect(kept.info, containsPair('mimetype', 'image/webp'));
        expect(kept.info, allOf(containsPair('w', 2), containsPair('h', 2)));
        final photo = await asSticker(jpg);
        expect(photo.info, allOf(containsPair('mimetype', 'image/png'), containsPair('w', 512), containsPair('h', 256)));
        expect(pictureType(photo.bytes), 'image/png');
        await expectLater(asSticker(utf8.encode('kein Bild')), throwsA(anything));
      }));

  testWidgets('Ein Sticker geht als Sticker raus, auch als Antwort', (t) => t.runAsync(() async {
        await start(types: ['m.sticker', 'm.image']);
        final quoted = Event(
            content: {'msgtype': 'm.text', 'body': 'Na?'},
            type: EventTypes.Message,
            eventId: EventId(r'$q'),
            senderId: UserId('@a:example.org'),
            originServerTs: DateTime.now(),
            room: room);
        server.gate = Completer();
        final m = account.outbox.sticker(room, await asSticker(webp), inReplyTo: quoted);
        await m.shown;
        final pending = timeline.events.single;
        expect(pending.messageType, MessageTypes.Sticker);
        expect(hasFile(pending) && isStickerImage(pending), isTrue);
        expect((await loadAttachment(pending)).bytes, webp, reason: 'schon vor dem Hochladen zu sehen');
        server.gate!.complete();
        expect(await m.sent, isTrue);
        final (type, body) = server.sent.single;
        expect(type, 'm.sticker');
        expect(body['info'], allOf(containsPair('mimetype', 'image/webp'), containsPair('w', 2)));
        expect((body['file'] as Map)['url'], startsWith('mxc://'));
        expect(((body['m.relates_to'] as Map)['m.in_reply_to'] as Map)['event_id'], r'$q');
        expect((client.database as _Database).files.keys.where((k) => k.startsWith('cache:')), isEmpty);
      }));

  testWidgets('Netzwerke ohne Sticker bekommen ein Bild', (t) => t.runAsync(() async {
        await start(types: ['m.image']);
        expect(await account.outbox.sticker(room, await asSticker(webp)).sent, isTrue);
        await sendStored(room, {'kind': 'sticker', 'from': 'STK-1.webp', 'body': 'Sticker', 'url': 'mxc://example.org/a'});
        for (final (type, body) in server.sent) {
          expect(type, 'm.room.message');
          expect(body['msgtype'], 'm.image');
        }
        expect(server.sent.last.$2.keys, isNot(contains('from')));
        expect(server.sent.last.$2.keys, isNot(contains('kind')));
      }));

  testWidgets('Ein gescheiterter Sticker bleibt beim erneuten Senden einer', (t) => t.runAsync(() async {
        await start(types: ['m.sticker', 'm.image']);
        server.refuseUpload = true;
        expect(await account.outbox.sticker(room, await asSticker(webp)).sent, isFalse);
        expect(timeline.events.single.status, EventStatus.error);
        server.refuseUpload = false;
        await account.outbox.retry(timeline.events.single);
        expect(server.sent.single.$1, 'm.sticker');
        expect(server.sent.single.$2['file'], isNotNull);

        server.refuseSend = true;
        await sendStored(room, {'kind': 'sticker', 'body': 'Sticker', 'url': 'mxc://example.org/a'}).catchError((_) => null);
        server.refuseSend = false;
        await account.outbox.retry(timeline.events.firstWhere((e) => e.status.isError));
        expect(server.sent.last.$1, 'm.sticker');
        expect(server.sent.last.$2['url'], 'mxc://example.org/a');
      }));

  testWidgets('Die Tastatur darf Sticker einfügen, Fotos erst nach Rückfrage', (t) async {
    await t.runAsync(() => start(types: ['m.sticker', 'm.image']));
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Composer(
                account: account,
                room: room,
                input: TextEditingController(),
                focus: FocusNode(),
                reply: null,
                edit: null,
                onDone: () {}))));
    final config = t.widget<TextField>(find.byType(TextField)).contentInsertionConfiguration!;
    expect(config.allowedMimeTypes.first, 'image/webp.wasticker');
    Future<void> insert(Uint8List b, bool Function() done) async {
      config.onContentInserted(KeyboardInsertedContent(mimeType: 'image/webp.wasticker', uri: 'content://x', data: b));
      for (var i = 0; i < 200 && !done(); i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    await insert(webp, () => server.sent.isNotEmpty);
    expect(server.sent.map((s) => s.$1), ['m.sticker']);
    await insert(png(40, 40), () => find.text('Send this image?').evaluate().isNotEmpty);
    expect(server.sent, hasLength(1));
    expect(find.text('Send this image?'), findsOneWidget);
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(server.sent, hasLength(1));
    await insert(gif, () => server.sent.length > 1);
    expect(server.sent.last.$1, 'm.room.message');
    expect((server.sent.last.$2['info'] as Map)['mimetype'], 'image/gif');
    await t.pumpWidget(const SizedBox());
    account.imports.dispose();
    await t.pump(const Duration(minutes: 1));
  });

  testWidgets('Sticker aus WhatsApp lassen sich auswählen und landen in der Sammlung', (t) async {
    final shots = Platform.environment['A11_SHOTS'];
    await t.runAsync(start);
    const channel = MethodChannel('a11chats/device');
    var allowed = false;
    final messenger = t.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (c) async => switch (c.method) {
          'askStickerFolder' => allowed = true,
          'stickers' => allowed ? [for (var i = 0; i < 3; i++) {'uri': 'content://s/$i', 'name': 'STK-$i.webp'}] : null,
          'readSticker' => webp,
          _ => null,
        });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    Future<void> wait() async {
      for (var i = 0; i < 10; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> open() async {
      await t.pumpWidget(MaterialApp(key: UniqueKey(), home: StickerImportPage(account: account)));
      await wait();
    }

    await open();
    await t.tap(find.text('Choose folder'));
    await wait();
    final tiles = find.bySemanticsLabel('Sticker');
    expect(tiles, findsNWidgets(3));
    await t.tap(tiles.at(0));
    await t.tap(tiles.at(2));
    await t.pump();
    if (shots != null) await expectLater(find.byType(MaterialApp), matchesGoldenFile('$shots/sticker_import.png'));
    await t.tap(find.text('Add 2'));
    await wait();
    expect([for (final s in account.store.stickers) s['from']], ['STK-0.webp', 'STK-2.webp']);
    expect(account.store.stickers.first['kind'], 'sticker');
    expect(server.accountData, isNot(contains('STK-0')), reason: 'auf dem Server nur verschlüsselt');

    // Was schon da ist, wird nicht noch einmal angeboten.
    await open();
    expect(find.bySemanticsLabel('Sticker'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    account.imports.dispose();
    await t.pump(const Duration(minutes: 1));
  });

  Map<String, dynamic> stored(int i) => {'kind': 'sticker', 'body': 'Sticker', 'url': 'mxc://example.org/s$i'};
  List<Object?> urls(Iterable<Map<String, dynamic>> all) => [for (final s in all) '${s['url']}'.split('/').last];

  testWidgets('Favoriten bleiben in einer vollen Sammlung und gehen nicht mit raus', (t) => t.runAsync(() async {
        await start(types: ['m.sticker', 'm.image']);
        final store = account.store;
        await store.addStickers([for (var i = 0; i < Store.stickerLimit; i++) stored(i)]);
        await store.setFavorite(stored(Store.stickerLimit - 1), true);
        await store.addStickers([stored(1000)]);
        expect(store.stickers, hasLength(Store.stickerLimit));
        expect(urls(store.stickers).first, 's1000');
        expect(urls(store.stickers.where(Store.isFavorite)), ['s299']);
        expect(urls(store.stickers), isNot(contains('s298')), reason: 'der älteste ohne Stern macht Platz');

        await sendStored(room, store.stickers.firstWhere(Store.isFavorite));
        expect(server.sent.single.$2.keys, isNot(contains('favorite')));

        await store.setFavorite(store.stickers.last, false);
        expect(store.stickers.where(Store.isFavorite), isEmpty);
        await store.setFavorite(stored(5), true);
        await store.removeSticker(stored(5));
        expect(urls(store.stickers), isNot(contains('s5')), reason: 'auch mit veraltetem Stand entfernt');
      }));

  testWidgets('Zuletzt gesendete Sticker stehen vorn, bei den Favoriten und in der Sammlung', (t) async {
    await t.runAsync(() => start(types: ['m.sticker', 'm.image']));
    final store = account.store;
    await t.runAsync(() async {
      await store.addStickers([for (var i = 0; i < 6; i++) stored(i)]);
      for (final i in [0, 1, 2]) {
        await store.setFavorite(stored(i), true);
      }
    });
    Future<void> wait() async {
      for (var i = 0; i < 10; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Composer(
                account: account,
                room: room,
                input: TextEditingController(),
                focus: FocusNode(),
                reply: null,
                edit: null,
                onDone: () {}))));
    Future<List<Object?>> open() async {
      await t.tap(find.byTooltip('Stickers and GIFs'));
      await wait();
      return urls(t.widgetList<StoredImage>(find.byType(StoredImage)).map((w) => w.content));
    }

    Future<void> send(int i) async {
      await t.tap(find.byWidgetPredicate((w) => w is StoredImage && w.content['url'] == stored(i)['url']));
      await wait();
    }

    expect(await open(), ['s0', 's1', 's2', 's3', 's4', 's5']);
    await send(5);
    expect(await open(), ['s0', 's1', 's2', 's5', 's3', 's4']);
    await send(2);
    expect(await open(), ['s2', 's0', 's1', 's5', 's3', 's4']);
    server.refuseSend = true;
    await send(4);
    server.refuseSend = false;
    expect(await open(), ['s2', 's0', 's1', 's5', 's3', 's4'], reason: 'nicht gesendet');
    expect(store.stickers.where(Store.isFavorite), hasLength(3));

    final before = server.accountData;
    await t.runAsync(() => store.stickerSent(stored(99)));
    await t.runAsync(() => store.stickerSent(stored(2)));
    expect(server.accountData, before, reason: 'nichts zu ändern');
    await t.pumpWidget(const SizedBox());
    account.imports.dispose();
    await t.pump(const Duration(minutes: 1));
  });

  testWidgets('Favoriten stehen in der Auswahl oben', (t) async {
    final shots = Platform.environment['A11_SHOTS'];
    await t.runAsync(start);
    await t.runAsync(() => account.store.addStickers([for (var i = 0; i < 3; i++) stored(i)]));
    Future<void> wait() async {
      for (var i = 0; i < 10; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    List<Object?> shown() => urls(t.widgetList<StoredImage>(find.byType(StoredImage)).map((w) => w.content));
    await t.pumpWidget(MaterialApp(home: Scaffold(body: StickerSheet(account: account))));
    await wait();
    expect(shown(), ['s0', 's1', 's2']);
    expect(find.text('Favorites'), findsNothing);

    await t.longPress(find.byType(StoredImage).last);
    await wait();
    await t.tap(find.text('Add to favorites'));
    await wait();
    expect(shown(), ['s2', 's0', 's1']);
    expect(t.getTopLeft(find.byType(StoredImage).first).dy, lessThan(t.getTopLeft(find.text('Your\nimage')).dy));
    if (shots != null) await expectLater(find.byType(MaterialApp), matchesGoldenFile('$shots/sticker_favorites.png'));

    await t.longPress(find.byType(StoredImage).first);
    await wait();
    await t.tap(find.text('Remove from favorites'));
    await wait();
    expect(shown(), ['s0', 's1', 's2']);
    expect(find.text('Favorites'), findsNothing);

    await t.tap(find.byType(StoredImage).first, buttons: kSecondaryButton);
    await wait();
    await t.tap(find.text('Remove from collection'));
    await wait();
    await t.tap(find.text('Remove'));
    await wait();
    expect(shown(), ['s1', 's2']);
    await t.pumpWidget(const SizedBox());
    account.imports.dispose();
    await t.pump(const Duration(minutes: 1));
  });
}

/// Die echte Verschlüsselung ist für Android gebaut und läuft hier nicht. Für den Ablauf genügt eine umkehrbare.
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

class _Server {
  Completer<void>? gate;
  bool refuseUpload = false, refuseSend = false;

  /// Art und Inhalt jeder angekommenen Nachricht.
  final sent = <(String, Map<String, dynamic>)>[];
  String accountData = '{}';

  Future<http.Response> answer(http.Request r) async {
    final path = r.url.path;
    http.Response json(Object body, [int status = 200]) =>
        http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});
    final no = json({'errcode': 'M_FORBIDDEN', 'error': 'nein'}, 403);
    if (path.contains('/upload')) {
      await gate?.future;
      return refuseUpload ? no : json({'content_uri': 'mxc://example.org/${sent.length}'});
    }
    if (path.contains('/download/')) return http.Response.bytes(png(40, 40, clear: true), 200);
    if (path.contains('/send/')) {
      if (refuseSend) return no;
      sent.add((path.split('/send/').last.split('/').first, jsonDecode(r.body) as Map<String, dynamic>));
      return json({'event_id': '\$${sent.length}'});
    }
    if (path.contains('/account_data/')) {
      if (r.method == 'PUT') accountData = r.body;
      return json(r.method == 'PUT' ? <String, Object>{} : jsonDecode(accountData) as Object);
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
