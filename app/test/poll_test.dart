import 'package:a11chats/chats/bubble.dart';
import 'package:a11chats/core/format.dart';
import 'package:a11chats/core/poll.dart';
import 'package:a11chats/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart';
// ignore: implementation_imports
import 'package:matrix/src/models/timeline_chunk.dart';
import 'package:shared_preferences/shared_preferences.dart';

const me = '@me:example.org', anna = '@whatsapp_1:example.org', ben = '@whatsapp_2:example.org';

class _Database extends Fake implements DatabaseApi {}

class _Room extends Room {
  _Room() : super(id: RoomId('!g:example.org'), client: Client('test', database: _Database())..userID = UserId(me));
  final sent = <(String, Map<String, dynamic>)>[];
  bool allowed = true;

  @override
  bool canSendEvent(String eventType) => allowed;

  @override
  Future<EventId?> sendEvent(Map<String, dynamic> content,
      {String type = EventTypes.Message,
      String? txid,
      Event? inReplyTo,
      String? editEventId,
      String? threadRootEventId,
      String? threadLastEventId,
      bool displayPendingEvent = true}) async {
    sent.add((type, content));
    return EventId('sent');
  }
}

void main() {
  setUpAll(initializeDateFormatting);

  late _Room room;
  var minute = 0;
  setUp(() {
    room = _Room();
    minute = 0;
  });

  Event event(String id, String type, String sender, Map<String, dynamic> content, {EventStatus status = EventStatus.synced}) => Event(
      content: content,
      type: type,
      eventId: EventId(id),
      senderId: UserId(sender),
      status: status,
      originServerTs: DateTime(2026, 12, 27, 12, minute++),
      room: room);

  /// So schickt die WhatsApp-Bridge eine Umfrage.
  Event poll({int most = 1, String type = EventTypes.Message}) => event('poll', type, anna, {
        'msgtype': 'm.text',
        'body': 'Wann?\n\n1. Freitag\n\n2. Samstag\n\n\n(This message is a poll. Please open WhatsApp to vote.)',
        'org.matrix.msc3381.poll.start': {
          'kind': 'org.matrix.msc3381.poll.disclosed',
          'max_selections': most,
          'question': {'org.matrix.msc1767.text': 'Wann?'},
          'answers': [
            {'id': 'fr', 'org.matrix.msc1767.text': 'Freitag'},
            {'id': 'sa', 'org.matrix.msc1767.text': 'Samstag'},
          ],
        },
      });

  Event vote(String id, String sender, List<String> answers, {EventStatus status = EventStatus.synced}) =>
      event(id, 'org.matrix.msc3381.poll.response', sender, {
        'm.relates_to': {'rel_type': 'm.reference', 'event_id': 'poll'},
        'org.matrix.msc3381.poll.response': {'answers': answers},
      }, status: status);

  Timeline timeline(List<Event> events) {
    final t = Timeline(room: room, chunk: TimelineChunk(events: events.reversed.toList()));
    addTearDown(t.cancelSubscriptions);
    return t;
  }

  test('Umfragen werden als Nachricht und als eigener Typ erkannt', () {
    for (final type in [EventTypes.Message, 'org.matrix.msc3381.poll.start']) {
      final p = Poll.of(poll(type: type))!;
      expect(p.question, 'Wann?');
      expect([for (final a in p.answers) a.text], ['Freitag', 'Samstag']);
    }
    expect(preview(poll()), 'Poll: Wann?');
    expect(Poll.of(poll())!.text, 'Wann?\n- Freitag\n- Samstag');
    expect(Poll.of(event('x', EventTypes.Message, anna, {'msgtype': 'm.text', 'body': 'Hallo'})), isNull);
    expect(Poll.of(event('x', EventTypes.Message, anna, {'body': 'a', 'org.matrix.msc3381.poll.start': {'question': 1}})), isNull);
  });

  test('Je Person zählt die letzte Stimme, eine leere nimmt sie zurück', () {
    final p = poll();
    final r = PollResult(p, timeline([p, vote('1', anna, ['fr']), vote('2', ben, ['fr']), vote('3', anna, ['sa']), vote('4', me, ['sa'])]));
    expect((r.votes('fr'), r.votes('sa'), r.voters, r.failed), (1, 2, 3, false));
    expect(r.mine, {'sa'});
    final back = PollResult(p, timeline([p, vote('1', me, ['fr']), vote('2', me, [])]));
    expect((back.votes('fr'), back.voters), (0, 0));
    expect(back.mine, isEmpty);
  });

  test('Eine nicht angekommene Stimme zählt nicht', () {
    final p = poll();
    final local = PollResult(p, timeline([p, vote('1', me, ['fr']), vote('2', me, ['sa'], status: EventStatus.error)]));
    expect(local.mine, {'fr'});
    expect(local.failed, isTrue);
    final bridge = PollResult(
        p,
        timeline([
          p,
          vote('1', me, ['sa']),
          event('s', 'com.beeper.message_send_status', '@whatsappbot:example.org', {
            'm.relates_to': {'rel_type': 'm.reference', 'event_id': '1'},
            'status': 'FAIL_PERMANENT',
          }),
        ]));
    expect(bridge.mine, isEmpty);
    expect((bridge.voters, bridge.failed), (0, true));
  });

  test('Nach dem Ende zählt keine Stimme mehr', () {
    final p = poll();
    final end = event('e', 'org.matrix.msc3381.poll.end', anna, {
      'm.relates_to': {'rel_type': 'm.reference', 'event_id': 'poll'},
      'org.matrix.msc3381.poll.end': <String, dynamic>{},
    });
    final r = PollResult(p, timeline([p, end, vote('1', me, ['fr'])]));
    expect((r.ended, r.voters), (true, 0));
  });

  test('Auswahl beachtet die erlaubte Zahl', () {
    final one = Poll.of(poll())!, two = Poll.of(poll(most: 2))!;
    expect(one.toggle({'fr'}, 'sa'), {'sa'});
    expect(one.toggle({'fr'}, 'fr'), isEmpty);
    expect(two.toggle({'fr'}, 'sa'), {'fr', 'sa'});
    expect(two.toggle({'fr', 'sa'}, 'x'), isNull);
  });

  Future<void> show(WidgetTester t, Event e, Timeline tl) async {
    SharedPreferences.setMockInitialValues({});
    final theme = ThemeSettings(await SharedPreferences.getInstance());
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: MessageBubble(
                event: e,
                timeline: tl,
                receipts: ReadReceipts(tl),
                theme: theme,
                first: true,
                showName: true,
                onReply: null,
                onActions: () {},
                onOpen: () {},
                onReact: (_, _) {}))));
    await t.pump();
  }

  testWidgets('Eine WhatsApp-Umfrage lässt sich in der Blase beantworten', (t) async {
    final p = poll(most: 2);
    await show(t, p, timeline([p, vote('1', me, ['fr'])]));
    expect(find.textContaining('open WhatsApp', findRichText: true), findsNothing);
    expect(find.text('Wann?'), findsOneWidget);
    await t.tap(find.text('Samstag'));
    await t.pump();
    final (type, content) = room.sent.single;
    expect(type, 'org.matrix.msc3381.poll.response');
    expect(content['m.relates_to'], {'rel_type': 'm.reference', 'event_id': 'poll'});
    expect(content['org.matrix.msc3381.poll.response'], {'answers': ['fr', 'sa']});
  });

  testWidgets('Wo Abstimmen nicht erlaubt ist, passiert nichts', (t) async {
    room.allowed = false;
    final p = poll();
    await show(t, p, timeline([p]));
    await t.tap(find.text('Samstag'));
    expect(room.sent, isEmpty);
  });
}
