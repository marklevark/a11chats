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

  testWidgets('Every network has its own bubble color, only while several are shown', (t) async {
    await open(t);
    Set<Color?> colors(String id) => {
          for (final c in t.widgetList<Container>(find.descendant(
              of: find.byWidgetPredicate((w) => w is MessageBubble && '${w.event.eventId}' == id),
              matching: find.byType(Container))))
            if (c.decoration case BoxDecoration(:final color)) color
        };
    Color of(String net) => networkStyles[net]!.bubble(Brightness.light, own: false);
    expect(colors('w1'), contains(of('whatsapp')));
    expect(colors('s1'), contains(of('signal')));
    await t.tap(find.widgetWithText(ChoiceChip, 'WhatsApp'));
    await t.pumpAndSettle();
    expect(colors('w1'), isNot(contains(of('whatsapp'))));
    await close(t);
  });

  test('Text stays readable on every bubble color', () {
    double contrast(Color a, Color b) {
      final x = a.computeLuminance() + 0.05, y = b.computeLuminance() + 0.05;
      return x > y ? x / y : y / x;
    }

    for (final d in designs.values) {
      for (final b in Brightness.values) {
        final ink = d.build(logoBlue, b).colorScheme.onSurface;
        for (final n in networkStyles.values) {
          for (final own in [true, false]) {
            expect(contrast(ink, n.bubble(b, own: own)), greaterThan(7), reason: '${n.name} $b own: $own');
          }
        }
      }
    }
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

  testWidgets('The button next to the text field shows and picks where a message goes', (t) async {
    await open(t);
    Finder field(String net) => find.byWidgetPredicate(
        (w) => w is Material && w.color == networkStyles[net]!.bubble(Brightness.light, own: true));
    expect(t.widget<TargetButton>(find.byType(TargetButton)).room, signal);
    expect(field('signal'), findsOneWidget);
    await t.tap(find.byType(TargetButton));
    await t.pumpAndSettle();
    await t.tap(find.descendant(of: find.byType(PopupMenuItem<Room>), matching: find.text('WhatsApp')));
    await t.pumpAndSettle();
    expect(target(t), whatsapp);
    expect(field('whatsapp'), findsOneWidget);
    expect(field('signal'), findsNothing);
    // What arrives elsewhere no longer changes it, an answer still goes where its message came from.
    await receive(t, text(signal, 's2', 6));
    expect(target(t), whatsapp);
    t.widget<MessageBubble>(find.byWidgetPredicate((w) => w is MessageBubble && '${w.event.eventId}' == 's2')).onReply!();
    await t.pumpAndSettle();
    expect(target(t), signal);
    expect(t.widget<TargetButton>(find.byType(TargetButton)).onPick, isNull);
    await t.tap(find.byTooltip('Cancel'));
    await t.pumpAndSettle();
    expect(target(t), whatsapp);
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

  testWidgets('Merged groups: the name says where it goes, and typing keeps the target', (t) async {
    final db = _Database();
    c = _Client(db)
      ..userID = UserId('@me:example.org')
      ..homeserver = Uri.parse('https://example.org')
      ..accessToken = 'token';
    Room group(String id, String name) {
      final r = Room(
          id: RoomId('!$id:example.org'), client: c, summary: RoomSummary.fromJson({'m.joined_member_count': 3}));
      for (final (type, content) in [
        ('m.room.name', {'name': name}),
        ('m.bridge', {'bridgebot': '@whatsappbot:example.org', 'com.beeper.room_type': 'default'}),
      ]) {
        // ignore: invalid_use_of_internal_member
        r.setState(StrippedStateEvent(
            type: type, content: content, senderId: UserId('@whatsappbot:example.org'), stateKey: type == 'm.bridge' ? 'x' : ''));
      }
      return r;
    }

    Event said(Room r, String id, int minute) => Event(
        content: {'msgtype': 'm.text', 'body': 'Text $id'},
        type: EventTypes.Message,
        eventId: EventId(id),
        senderId: UserId('@whatsapp_1:example.org'),
        status: EventStatus.synced,
        originServerTs: DateTime(2026, 12, 20, 12, minute),
        room: r);
    final family = group('family', 'Family'), work = group('work', 'Work');
    c.rooms.addAll([family, work]);
    expect(family.isGroup, isTrue);
    expect(family.canMergeWith(work), isTrue);
    expect(family.memberCount, 2, reason: 'the account of the bridge does not count');
    expect(family.canMergeWith(family), isFalse);
    db.events[family.id] = [said(family, 'f1', 2)];
    db.events[work.id] = [said(work, 'k1', 1)];
    account = AccountService(c, prefs);
    await t.pumpWidget(
        MaterialApp(home: ChatPage(rooms: [family, work], account: account, theme: ThemeSettings(prefs))));
    await t.pumpAndSettle();
    expect(target(t), family);
    expect(find.text('Message via Family (WhatsApp)'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Work (WhatsApp)'), findsOneWidget);

    // Both are in WhatsApp and have the same color, so the bubble names the group.
    Finder inBubble(String id, String text) => find.descendant(
        of: find.byWidgetPredicate((w) => w is MessageBubble && '${w.event.eventId}' == id), matching: find.text(text));
    expect(inBubble('f1', 'Family'), findsWidgets);
    expect(inBubble('k1', 'Work'), findsWidgets);

    await t.enterText(find.byType(TextField), 'Only for the family');
    await t.pump();
    expect(find.descendant(of: find.byType(Composer), matching: find.text('Family (WhatsApp)')), findsOneWidget);
    await receive(t, said(work, 'k2', 5));
    expect(target(t), family, reason: 'half-written text must not go to other people');
    await t.enterText(find.byType(TextField), '');
    await receive(t, said(work, 'k3', 6));
    expect(target(t), work);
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
