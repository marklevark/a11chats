import 'dart:typed_data';

import 'package:a11chats/chats/avatar.dart';
import 'package:a11chats/chats/bubble.dart';
import 'package:a11chats/chats/chat_page.dart';
import 'package:a11chats/chats/chats_page.dart';
import 'package:a11chats/core/account.dart';
import 'package:a11chats/core/networks.dart';
import 'package:a11chats/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart' hide Visibility;
// ignore: implementation_imports
import 'package:matrix/matrix_api_lite/generated/fixed_model.dart' show FileResponse;
import 'package:shared_preferences/shared_preferences.dart';

const anna = '@whatsapp_0:example.org';

/// Was die App nicht neu aufbauen, neu laden oder neu berechnen soll.
void main() {
  late SharedPreferences prefs;
  setUpAll(initializeDateFormatting);
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  _Client people(int count) {
    final c = _Client(_Database())
      ..userID = UserId('@me:example.org')
      ..homeserver = Uri.parse('https://example.org')
      ..accessToken = 'token';
    for (var i = 0; i < count; i++) {
      final r = Room(
          id: RoomId('!r$i:example.org'),
          client: c,
          summary: RoomSummary.fromJson({'m.joined_member_count': 2, 'm.heroes': ['@whatsapp_$i:example.org']}));
      // ignore: invalid_use_of_internal_member
      r.setState(StrippedStateEvent(
          type: 'm.room.name', content: {'name': 'Person $i'}, senderId: UserId(anna), stateKey: ''));
      // ignore: invalid_use_of_internal_member
      r.lastEvent = _text(r, 'l$i', 'Hallo $i', DateTime(2026, 12, 20).subtract(Duration(minutes: i)));
      c.rooms.add(r);
    }
    c.accountData['m.direct'] = BasicEvent(type: 'm.direct', content: {
      for (var i = 0; i < count; i++) '@whatsapp_$i:example.org': ['!r$i:example.org']
    });
    return c;
  }

  Future<void> close(WidgetTester t, AccountService account) async {
    await t.pumpWidget(const SizedBox());
    account.imports.dispose();
    await t.pump(const Duration(minutes: 1));
  }

  test('Das Gegenüber stimmt mit dem SDK überein und folgt Änderungen', () {
    final c = people(3);
    for (final r in c.rooms) {
      expect(r.partner, r.directChatMatrixID);
      expect(r.network?.id, 'whatsapp');
      expect(r.isGroup, isFalse);
    }
    c.accountData['m.direct'] = BasicEvent(type: 'm.direct', content: {
      '@whatsappbot:example.org': ['!r1:example.org'],
      'kaputt': 'kein Verzeichnis',
    });
    expect([for (final r in c.rooms) r.partner], [null, '@whatsappbot:example.org', null]);
    expect(c.rooms[1].isBridgeControl, isTrue);
  });

  group('Chatliste', () {
    testWidgets('Rückt ein Chat nach oben, wandern die anderen Zeilen mit', (t) async {
      final c = people(40);
      final account = AccountService(c, prefs);
      await t.pumpWidget(MaterialApp(home: ChatsPage(account: account, theme: ThemeSettings(prefs), onOpenNetworks: () {})));
      await t.pump();
      Element row(int i) => t.element(find.ancestor(of: find.text('Person $i'), matching: find.byType(ListTile)));
      final before = [row(0), row(1), row(3)];
      final r = c.rooms[2];
      // ignore: invalid_use_of_internal_member
      r.lastEvent = _text(r, 'neu', 'Neu', DateTime(2026, 12, 21));
      c.onSync.add(SyncUpdate(nextBatch: 'a'));
      await t.idle();
      await t.pump();
      expect(t.getTopLeft(find.text('Person 2')).dy, lessThan(t.getTopLeft(find.text('Person 0')).dy));
      expect([row(0), row(1), row(3)], before);

      await close(t, account);
    });

    testWidgets('Geht die Tastatur auf, wird keine Zeile neu aufgebaut', (t) async {
      final account = AccountService(people(40), prefs);
      // Wie in der App: außen herum eine Seite, die der Tastatur Platz macht.
      await t.pumpWidget(MaterialApp(
          home: Scaffold(body: ChatsPage(account: account, theme: ThemeSettings(prefs), onOpenNetworks: () {}))));
      await t.pump();
      final height = t.getSize(find.byType(ChatsPage)).height;
      final before = t.widget(find.byType(ListTile).first);
      t.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(t.view.resetViewInsets);
      await t.pump();
      expect(t.getSize(find.byType(ChatsPage)).height, lessThan(height));
      expect(t.widget(find.byType(ListTile).first), same(before));
      await close(t, account);
    });
  });

  group('Verlauf', () {
    late _Client c;
    late Room r;
    late AccountService account;

    Future<void> open(WidgetTester t, int count) async {
      c = people(1);
      r = c.rooms.single;
      (c.database as _Database).events = [
        for (var i = 0; i < count; i++)
          _text(r, 'e$i', 'Nachricht $i', DateTime(2026, 12, 20).subtract(Duration(minutes: i)))
      ];
      account = AccountService(c, prefs);
      await t.pumpWidget(MaterialApp(home: ChatPage(rooms: [r], account: account, theme: ThemeSettings(prefs))));
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> receive(WidgetTester t, Event e) async {
      c.onTimelineEvent.add(e);
      await t.idle();
      await t.pump();
    }

    MessageBubble bubble(WidgetTester t, String id) => t.widget(find.byWidgetPredicate(
        (w) => w is MessageBubble && w.event.eventId.toString() == id,
        skipOffstage: false));

    testWidgets('Eine neue Nachricht lässt die anderen Zeilen und ihre Bilder in Ruhe', (t) async {
      c = people(1);
      final photo = Event(
          content: {
            'msgtype': 'm.image',
            'body': 'p.png',
            'url': 'mxc://example.org/foto',
            'info': {'w': 400, 'h': 300, 'mimetype': 'image/png', 'size': 900}
          },
          type: EventTypes.Message,
          eventId: EventId('foto'),
          senderId: UserId(anna),
          status: EventStatus.synced,
          originServerTs: DateTime(2026, 12, 19, 23, 58, 30),
          room: c.rooms.single);
      r = c.rooms.single;
      final db = c.database as _Database;
      db.files['mxc://example.org/foto'] = img.encodePng(img.Image(width: 400, height: 300));
      db.events = [
        for (var i = 0; i < 40; i++)
          i == 2 ? photo : _text(r, 'e$i', 'Nachricht $i', DateTime(2026, 12, 20).subtract(Duration(minutes: i)))
      ];
      account = AccountService(c, prefs);
      await t.pumpWidget(MaterialApp(home: ChatPage(rooms: [r], account: account, theme: ThemeSettings(prefs))));
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      final spinner = find.descendant(of: find.byType(MessageBubble), matching: find.byType(CircularProgressIndicator));
      expect(find.descendant(of: find.byType(MessageBubble), matching: find.byType(Image)), findsOneWidget);
      expect(spinner, findsNothing);
      final before = [for (final id in ['e1', 'foto', 'e5']) bubble(t, id)];
      await receive(t, _text(r, 'neu', 'Ganz neu', DateTime(2026, 12, 21)));
      expect(spinner, findsNothing, reason: 'das Foto lädt nicht neu');
      expect([for (final id in ['e1', 'foto', 'e5']) bubble(t, id)], [for (final b in before) same(b)]);
      await t.pumpAndSettle();
      expect(find.textContaining('Ganz neu', findRichText: true), findsOneWidget);
      await close(t, account);
    });

    testWidgets('Reaktion, Bearbeitung und Lesebestätigung erscheinen trotzdem sofort', (t) async {
      await open(t, 10);
      final other = bubble(t, 'e4');
      await receive(
          t,
          Event(
              content: {'m.relates_to': {'rel_type': 'm.annotation', 'event_id': 'e3', 'key': '🎉'}},
              type: EventTypes.Reaction,
              eventId: EventId('r1'),
              senderId: UserId(anna),
              status: EventStatus.synced,
              originServerTs: DateTime(2026, 12, 21),
              room: r));
      expect(find.text('🎉'), findsOneWidget);
      await receive(
          t,
          Event(
              content: {
                'msgtype': 'm.text',
                'body': '* Geändert',
                'm.new_content': {'msgtype': 'm.text', 'body': 'Geändert'},
                'm.relates_to': {'rel_type': 'm.replace', 'event_id': 'e2'}
              },
              type: EventTypes.Message,
              eventId: EventId('b1'),
              senderId: UserId(anna),
              status: EventStatus.synced,
              originServerTs: DateTime(2026, 12, 21),
              room: r));
      expect(find.textContaining('Geändert', findRichText: true), findsOneWidget);
      expect(find.textContaining('Nachricht 2', findRichText: true), findsNothing);
      expect(bubble(t, 'e4'), same(other));

      final own = Event(
          content: {'msgtype': 'm.text', 'body': 'Von mir'},
          type: EventTypes.Message,
          eventId: EventId('own'),
          senderId: c.userID!,
          status: EventStatus.synced,
          originServerTs: DateTime(2026, 12, 21, 1),
          room: r);
      await receive(t, own);
      await t.pumpAndSettle();
      expect(find.byWidgetPredicate((w) => w is Icon && w.semanticLabel == 'read'), findsNothing);
      r.receiptState.global.otherUsers[anna] = LatestReceiptStateData(EventId('own'), 0);
      c.onSync.add(SyncUpdate(nextBatch: 'x', rooms: RoomsUpdate(join: {r.id: JoinedRoomUpdate()})));
      await t.idle();
      await t.pump();
      expect(find.byWidgetPredicate((w) => w is Icon && w.semanticLabel == 'read'), findsWidgets);
      await close(t, account);
    });

    testWidgets('Neues gleitet herein, ohne Animationen ist es sofort da', (t) async {
      await open(t, 10);
      double height(String id) => t
          .getSize(find.ancestor(
              of: find.byWidgetPredicate((w) => w is MessageBubble && w.event.eventId.toString() == id,
                  skipOffstage: false),
              matching: find.byType(Arriving, skipOffstage: false)))
          .height;
      final full = height('e1');
      await receive(t, _text(r, 'n1', 'Neu 1', DateTime(2026, 12, 21)));
      expect(height('n1'), lessThan(full / 2));
      await t.pumpAndSettle();
      expect(height('n1'), greaterThanOrEqualTo(full));

      t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await receive(t, _text(r, 'n2', 'Neu 2', DateTime(2026, 12, 21, 0, 1)));
      expect(height('n2'), greaterThanOrEqualTo(full));
      await close(t, account);
    });

    testWidgets('Auch weit oben im Verlauf wird nur die neue Zeile aufgebaut', (t) async {
      await open(t, 600);
      final list = t.state<ScrollableState>(
          find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable)).first);
      for (var i = 0; i < 40 && list.position.pixels < 15000; i++) {
        list.position.jumpTo(list.position.maxScrollExtent);
        await t.pump();
        await t.pump(const Duration(milliseconds: 50));
      }
      expect(list.position.pixels, greaterThan(15000));
      await t.pumpAndSettle();
      final built = _countBuilds<MessageBubble>();
      await receive(t, _text(r, 'neu', 'Neu', DateTime(2026, 12, 21)));
      expect(built(), lessThan(5));
      await close(t, account);
    });

    testWidgets('Beim Öffnen entstehen die Zeilen auf mehrere Bilder verteilt', (t) async {
      c = people(1);
      r = c.rooms.single;
      (c.database as _Database).events = [
        for (var i = 0; i < 100; i++)
          _text(r, 'e$i', 'Nachricht $i', DateTime(2026, 12, 20).subtract(Duration(minutes: i)))
      ];
      account = AccountService(c, prefs);
      await t.pumpWidget(const MaterialApp(home: Scaffold()));
      t.state<NavigatorState>(find.byType(Navigator)).push(MaterialPageRoute<void>(
          builder: (_) => ChatPage(rooms: [r], account: account, theme: ThemeSettings(prefs))));
      final counts = <int>[];
      for (var i = 0; i < 12; i++) {
        final built = _countBuilds<MessageBubble>();
        await t.pump(const Duration(milliseconds: 16));
        counts.add(built());
      }
      expect(counts.every((n) => n <= 4), isTrue, reason: '$counts');
      // Noch während des Übergangs ist der Bildschirm voll.
      expect(ModalRoute.of(t.element(find.byType(ChatPage)))!.animation!.isCompleted, isFalse);
      final list = find.byType(CustomScrollView), rows = find.byType(MessageBubble);
      expect(t.getTopLeft(rows.last).dy, lessThanOrEqualTo(t.getTopLeft(list).dy + 60));
      await t.pumpAndSettle();
      expect(find.byType(MessageBubble, skipOffstage: false).evaluate().length, greaterThan(rows.evaluate().length));
      await close(t, account);
    });

    testWidgets('Der Pfeil nach unten baut den Verlauf nicht neu auf und verschwindet wieder', (t) async {
      await open(t, 40);
      final arrow = find.byIcon(Icons.keyboard_arrow_down);
      expect(arrow, findsNothing);
      final list = t.state<ScrollableState>(
          find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable)).first);
      list.position.jumpTo(290);
      await t.pumpAndSettle();
      final page = t.widget(find.byType(CustomScrollView));
      list.position.jumpTo(320);
      await t.pumpAndSettle();
      expect(arrow, findsOneWidget);
      expect(t.widget(find.byType(CustomScrollView)), same(page));
      await t.tap(arrow);
      await t.pumpAndSettle();
      expect(list.position.pixels, 0);
      expect(arrow, findsNothing);
      await close(t, account);
    });
  });

  test('Ein Profilbild wird nur einmal vom Server geholt und bleibt auf dem Gerät', () async {
    final c = people(1), uri = Uri.parse('mxc://example.org/einmal');
    final bytes = await loadAvatar(c, uri);
    await loadAvatar(c, uri);
    expect(c.asked, 1);
    final files = (c.database as _Database).files;
    expect(files.values.single, bytes);
    expect(files.keys.single, isNot('$uri'), reason: 'nicht mit dem Original verwechseln');

    // Nach einem Neustart ist nur noch die Datei da.
    final stored = Uri.parse('mxc://example.org/vorhanden');
    files['$stored?avatar=128'] = Uint8List.fromList([1, 2, 3]);
    expect(await loadAvatar(c, stored), [1, 2, 3]);
    expect(c.asked, 1);
  });
}

/// Zählt, wie oft Flutter ein [T] ab jetzt aufbaut.
int Function() _countBuilds<T extends Widget>() {
  var count = 0;
  debugOnRebuildDirtyWidget = (e, _) => e.widget is T ? count++ : null;
  return () {
    debugOnRebuildDirtyWidget = null;
    return count;
  };
}

Event _text(Room r, String id, String text, DateTime at) => Event(
    content: {'msgtype': 'm.text', 'body': text},
    type: EventTypes.Message,
    eventId: EventId(id),
    senderId: UserId(anna),
    status: EventStatus.synced,
    originServerTs: at,
    room: r);

class _Client extends Client {
  _Client(DatabaseApi database) : super('test', database: database);
  int asked = 0;
  @override
  Future<FileResponse> getContentThumbnail(String serverName, String mediaId, int width, int height,
      {Method? method, bool? allowRemote, int? timeoutMs, bool? allowRedirect, bool? animated}) async {
    asked++;
    return FileResponse(contentType: 'image/png', data: img.encodePng(img.Image(width: 8, height: 8)));
  }
}

class _Database extends Fake implements DatabaseApi {
  List<Event> events = [];
  final files = <String, Uint8List>{};
  @override
  int get maxFileSize => 1 << 20;
  @override
  Future<Uint8List?> getFile(Uri mxcUri) async => files['$mxcUri'];
  @override
  Future<void> storeFile(Uri mxcUri, Uint8List bytes, int time) async => files['$mxcUri'] = bytes;
  @override
  Future<List<Event>> getEventList(Room room, {int start = 0, bool onlySending = false, int? limit}) async =>
      events.skip(start).take(limit ?? 30).toList();
  @override
  Future<User?> getUser(UserId userId, Room room) async => null;
  @override
  Future<List<Event>> getUnimportantRoomEventStatesForRoom(List<String> events, Room room) async => [];
}
