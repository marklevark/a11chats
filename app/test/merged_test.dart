import 'package:a11chats/chats/bubble.dart';
import 'package:a11chats/chats/chat_page.dart';
import 'package:a11chats/chats/composer.dart';
import 'package:a11chats/core/account.dart';
import 'package:a11chats/core/networks.dart';
import 'package:a11chats/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart' hide Visibility;
import 'package:shared_preferences/shared_preferences.dart';

/// Über welches Netzwerk bei zusammengefassten Chats geschrieben wird.
void main() {
  late SharedPreferences prefs;
  late _Client c;
  late AccountService account;
  late Room whatsapp, signal;
  setUpAll(initializeDateFormatting);
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  Event text(Room r, String id, int minute, {bool own = false}) => Event(
      content: {'msgtype': 'm.text', 'body': 'Text $id'},
      type: EventTypes.Message,
      eventId: EventId(id),
      senderId: own ? c.userID! : UserId(r.directChatMatrixID!),
      status: EventStatus.synced,
      originServerTs: DateTime(2026, 12, 20, 12, minute),
      room: r);

  Future<void> open(WidgetTester t) async {
    final db = _Database();
    c = _Client(db)
      ..userID = UserId('@me:example.org')
      ..homeserver = Uri.parse('https://example.org')
      ..accessToken = 'token';
    Room room(String net) => Room(
        id: RoomId('!$net:example.org'),
        client: c,
        summary: RoomSummary.fromJson({'m.joined_member_count': 2, 'm.heroes': ['@${net}_1:example.org']}));
    c.rooms.addAll([whatsapp = room('whatsapp'), signal = room('signal')]);
    c.accountData['m.direct'] = BasicEvent(type: 'm.direct', content: {
      for (final net in ['whatsapp', 'signal']) '@${net}_1:example.org': ['!$net:example.org']
    });
    db.events[whatsapp.id] = [text(whatsapp, 'w1', 1)];
    db.events[signal.id] = [text(signal, 's1', 2)];
    account = AccountService(c, prefs);
    await t.pumpWidget(MaterialApp(
        home: ChatPage(rooms: [whatsapp, signal], account: account, theme: ThemeSettings(prefs))));
    await t.pumpAndSettle();
  }

  Future<void> receive(WidgetTester t, Event e) async {
    c.onTimelineEvent.add(e);
    await t.idle();
    await t.pumpAndSettle();
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    account.imports.dispose();
    await t.pump(const Duration(minutes: 1));
  }

  Room target(WidgetTester t) => t.widget<Composer>(find.byType(Composer)).room;

  testWidgets('Geschrieben wird über das Netzwerk der letzten Nachricht, auch einer eigenen', (t) async {
    await open(t);
    expect(target(t), signal);
    expect(find.text('Message via Signal'), findsOneWidget);
    expect(find.descendant(of: find.byType(Composer), matching: find.byType(ChoiceChip)), findsNothing);
    await receive(t, text(whatsapp, 'w3', 4, own: true));
    expect(target(t), whatsapp);
    await receive(t, text(signal, 's2', 5));
    expect(target(t), signal);

    // Auch beim Tippen, ohne Text oder Tastatur zu verlieren.
    await t.enterText(find.byType(TextField), 'Halb fertig');
    await receive(t, text(whatsapp, 'w4', 6));
    expect(target(t), whatsapp);
    expect(find.text('Halb fertig'), findsOneWidget);
    expect(t.testTextInput.isVisible, isTrue);
    await close(t);
  });

  testWidgets('Beim Wechsel des Netzwerks steht nur das Logo, der Screenreader nennt den Namen', (t) async {
    await open(t);
    await receive(t, text(signal, 's2', 3));
    Finder inBubble(String id, Finder f) => find.descendant(
        of: find.byWidgetPredicate((w) => w is MessageBubble && '${w.event.eventId}' == id), matching: f);
    // Die Zeile liegt unsichtbar ein zweites Mal im Text und hält dort den Platz frei.
    for (final (id, name, logo) in [('w1', 'WhatsApp', true), ('s1', 'Signal', true), ('s2', 'Signal', false)]) {
      expect(inBubble(id, find.byType(NetworkLogo)), logo ? findsWidgets : findsNothing);
      expect(inBubble(id, find.text(name)), findsNothing);
      expect(inBubble(id, find.byWidgetPredicate((w) => w is Text && (w.semanticsLabel ?? '').endsWith('via $name'))),
          findsWidgets);
    }
    await close(t);
  });

  testWidgets('Der Filter oben bestimmt das Netzwerk', (t) async {
    await open(t);
    await t.tap(find.widgetWithText(ChoiceChip, 'WhatsApp'));
    await t.pumpAndSettle();
    expect(target(t), whatsapp);
    await receive(t, text(signal, 's2', 6));
    expect(target(t), whatsapp);
    await t.tap(find.widgetWithText(ChoiceChip, 'All'));
    await t.pumpAndSettle();
    expect(target(t), signal);
    await close(t);
  });

  testWidgets('Eine Antwort geht dorthin, wo die Nachricht herkam', (t) async {
    await open(t);
    t.widget<MessageBubble>(find.byWidgetPredicate((w) => w is MessageBubble && '${w.event.eventId}' == 'w1')).onReply!();
    await t.pumpAndSettle();
    expect(target(t), whatsapp);
    await receive(t, text(signal, 's2', 6));
    expect(target(t), whatsapp);
    await t.tap(find.byTooltip('Cancel'));
    await t.pumpAndSettle();
    expect(target(t), signal);
    await close(t);
  });
}

class _Client extends Client {
  _Client(DatabaseApi database) : super('test', database: database);
  @override
  Future<void> setTyping(String userId, String roomId, bool typing, {int? timeout}) async {}
}

class _Database extends Fake implements DatabaseApi {
  final events = <String, List<Event>>{};
  @override
  int get maxFileSize => 1 << 20;
  @override
  Future<List<Event>> getEventList(Room room, {int start = 0, bool onlySending = false, int? limit}) async =>
      (events[room.id] ?? []).skip(start).take(limit ?? 30).toList();
  @override
  Future<User?> getUser(UserId userId, Room room) async => null;
  @override
  Future<List<Event>> getUnimportantRoomEventStatesForRoom(List<String> events, Room room) async => [];
}
