// ignore_for_file: invalid_use_of_internal_member
import 'dart:convert';

import 'package:a11chats/api.dart';
import 'package:a11chats/chats/dialogs.dart';
import 'package:a11chats/chats/media.dart';
import 'package:a11chats/connect_page.dart';
import 'package:a11chats/core/contacts.dart';
import 'package:a11chats/core/i18n.dart';
import 'package:a11chats/core/logos.dart';
import 'package:a11chats/core/networks.dart';
import 'package:a11chats/core/poll.dart';
import 'package:a11chats/networks_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart' hide Contact;
// ignore: implementation_imports
import 'package:matrix/src/models/timeline_chunk.dart';

class _Database extends Fake implements DatabaseApi {}

const me = '@me:example.org';
final session = Session(Uri.parse('https://chat.example.org'), me, 'token');

class _Room extends Room {
  _Room(String net, {int members = 2, String? type, String? type2, Map<String, Object?>? features})
      : super(id: RoomId('!g:example.org'), client: Client('test', database: _Database())..userID = UserId(me)) {
    void state(String type, String key, Map<String, Object?> content) => setState(StrippedStateEvent(
        type: type, content: content, senderId: UserId('@${net}bot:example.org'), stateKey: key));
    state('m.bridge', 'x', {
      'bridgebot': '@${net}bot:example.org',
      'com.beeper.room_type': ?type,
      'com.beeper.room_type.v2': ?type2,
    });
    if (features != null) state('com.beeper.room_features', '', features);
    summary = RoomSummary.fromJson({'m.joined_member_count': members});
  }

  final sent = <Map<String, dynamic>>[];
  @override
  bool canSendEvent(String eventType) => true;
  @override
  Future<EventId?> sendEvent(Map<String, dynamic> content,
      {String type = EventTypes.Message,
      String? txid,
      Event? inReplyTo,
      String? editEventId,
      String? threadRootEventId,
      String? threadLastEventId,
      bool displayPendingEvent = true}) async {
    sent.add(content);
    return EventId('sent');
  }
}

http.Response json(Object? body, [int status = 200]) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json; charset=utf-8'});

Map<String, Object?> input(String step, List<Map<String, Object?>> fields, {String? text, List<Object?>? attachments}) => {
      'login_id': 'L',
      'step_id': step,
      'type': 'user_input',
      'instructions': ?text,
      'user_input': {'fields': fields, 'attachments': ?attachments},
    };

void main() {
  group('Chatname ohne Angabe der Bridge', () {
    const bot = '@discordbot:example.org', anna = '@discord_1:example.org', ben = '@discord_2:example.org';
    _Room room(List<String> heroes, {String? partner}) {
      final r = _Room('discord')..summary = RoomSummary.fromJson({'m.joined_member_count': 3, 'm.heroes': heroes});
      for (final (id, name) in [(bot, 'Discord bridge bot'), (anna, 'Anna'), (ben, 'Ben')]) {
        r.setState(StrippedStateEvent(
            type: EventTypes.RoomMember,
            content: {'membership': 'join', 'displayname': name},
            senderId: UserId(id),
            stateKey: id));
      }
      if (partner != null) {
        r.client.accountData['m.direct'] = BasicEvent(type: 'm.direct', content: {
          partner: [r.id.toString()]
        });
      }
      return r;
    }

    test('nennt im Direktchat nur das Gegenüber', () {
      expect(room([bot, anna], partner: anna).title, 'Anna');
      expect(room([anna], partner: anna).title, 'Anna');
      expect(room([bot], partner: anna).title, 'Anna');
    });

    test('nennt in Gruppen alle außer dem Bot', () {
      expect(room([bot, anna, ben]).title, 'Group with Anna, Ben');
      expect(room([bot]).title, 'Empty chat');
    });

    test('lässt eigene Namen und den Chat mit dem Bot in Ruhe', () {
      final named = room([bot, anna], partner: anna)
        ..setState(StrippedStateEvent(
            type: EventTypes.RoomName, content: {'name': 'Lerngruppe'}, senderId: UserId(bot), stateKey: ''));
      expect(named.title, 'Lerngruppe');
      expect(room([bot], partner: bot).title, 'Discord bridge bot');
    });
  });

  setUp(() => language = 'en');
  tearDown(() => language = 'en');

  Future<void> connect(WidgetTester tester, String network, MockClient client) async {
    await tester.pumpWidget(MaterialApp(home: ConnectPage(api: Api(session, client), network: networkStyles[network]!)));
    await tester.pumpAndSettle();
  }

  testWidgets('Jedes Netzwerk hat ein Logo, das sich zeichnen lässt', (tester) async {
    expect(logoPaths.keys.toSet(), networkStyles.keys.toSet());
    await tester.pumpWidget(MaterialApp(
        home: Row(children: [for (final n in networkStyles.values) NetworkLogo(n, size: 24)])));
    expect(tester.takeException(), isNull);
    for (final MapEntry(:key, :value) in networkStyles.entries) {
      expect(value.id, key);
      expect(value.preferred, isNotEmpty);
    }
  });

  test('Ob ein Chat eine Gruppe ist, sagt die Bridge', () {
    expect(_Room('discord').isGroup, isTrue, reason: 'Kanal, von dem nur zwei Mitglieder bekannt sind');
    expect(_Room('discord', type: 'dm', type2: 'group_dm').isGroup, isTrue);
    expect(_Room('telegram', members: 3, type: 'dm', type2: 'dm').isGroup, isFalse);
    expect(_Room('telegram', members: 3, type: 'dm').isGroup, isFalse, reason: 'ältere Bridge');
    for (final n in networkStyles.keys) {
      expect(_Room(n).network?.id, n);
    }
  });

  test('Reaktionen halten sich an das, was der Chat erlaubt', () {
    const usual = ['👍', '❤️', '😂'];
    expect(_Room('whatsapp').reactions(usual), usual);
    expect(_Room('telegram', features: {'allowed_reactions': <String>[]}).reactions(usual), usual);
    expect(_Room('telegram', features: {'allowed_reactions': ['🔥', '❤', '👍', '🎉']}).reactions(usual), ['👍', '❤️', '🔥']);
    expect(_Room('telegram', features: {'allowed_reactions': ['🔥']}).reactions(usual), ['🔥']);
  });

  test('Kontakte: Benutzername, Kennung und was nicht ins Telefonbuch gehört', () {
    Contact of(String net, String id, List<String> identifiers, {String name = 'Anna'}) => Contact.fromJson(
        net, {'id': id, 'name': name, 'identifiers': identifiers, 'mxid': '@${net}_$id:example.org', 'dm_room_mxid': '!$id'});
    final anna = of('telegram', '42', ['tel:+491700000000', 'telegram:anna']);
    expect((anna.phone, anna.username, anna.remoteId), ('+491700000000', 'anna', '42'));
    expect(of('discord', '7', ['discord:ben']).username, 'ben');
    expect(of('facebook', '9', []).remoteId, '9');
    expect(const Contact(network: 'signal', id: 'x', name: 'x', mxid: '@signal_ab-cd:example.org').remoteId, isNull);
    final book = addressBook([
      anna,
      of('telegram', '5', ['telegram:WetterBot'], name: 'Wetter'),
      of('telegram', '777000', [], name: 'Telegram'),
      of('discord', '7', ['discord:robot'], name: 'Ben'),
    ], (r) => [r]);
    expect([for (final p in book) (p['name'], p['network'])], [('Anna', 'Telegram'), ('Ben', 'Discord')]);
  });

  test('Texte der Bridges werden übersetzt, unbekannte bleiben stehen', () {
    language = 'de';
    expect(trBridge('Incorrect code'), 'Der Code ist falsch.');
    expect(trBridge('The code was sent to your email (a***@example.com)'), 'Der Code kommt per E-Mail (a***@example.com)');
    expect(
        trBridge('Couldn\'t verify your PIN. Messenger reports 1 attempt remaining.\n\nEnter your Messenger secure storage PIN '
            'to restore encrypted chat history. Leave it empty to continue without restoring history.'),
        'Die PIN stimmt nicht. Laut Messenger bleibt noch 1 Versuch.\n\nGib die PIN für den sicheren Speicher ein, um die '
        'alten Nachrichten zu laden. Ohne PIN geht es ohne sie weiter.');
    expect(trBridge('Facebook rejected that login. Re-enter your Facebook password.'),
        'Facebook hat die Anmeldung abgelehnt. Gib dein Facebook-Passwort noch einmal ein.');
    expect(trBridge('Something new. Really.'), 'Something new. Really.');
  });

  testWidgets('Telegram: Code, falscher Code und zusätzliches Passwort', (tester) async {
    language = 'de';
    final sent = <Map<String, Object?>>[];
    final code = {'id': 'code', 'type': '2fa_code', 'name': 'Code'};
    await connect(tester, 'telegram', MockClient((r) async {
      final path = r.url.path.split('/v3/').last;
      if (path == 'whoami') return json({'logins': []});
      if (path == 'login/flows') return json({'flows': [{'id': 'qr'}, {'id': 'bot'}, {'id': 'phone'}]});
      if (path == 'login/start/phone') {
        return json(input('phone', [{'id': 'phone_number', 'type': 'phone_number', 'name': 'Phone number', 'description': 'Include the country code with +'}]));
      }
      if (path.startsWith('login/cancel')) return json({});
      sent.add((jsonDecode(r.body) as Map).cast());
      return json(switch (sent.length) {
        1 => input('code', [{...code, 'description': 'The code was sent to the Telegram app on your phone'}],
            text: 'Enter the login code Telegram sent you'),
        2 => input('code', [code], text: 'Incorrect code'),
        _ => input('password', [{'id': 'password', 'type': 'password', 'name': 'Password'}],
            text: 'You have two-factor authentication enabled.'),
      });
    }));
    Future<void> next(String text) async {
      await tester.enterText(find.byType(TextField), text);
      await tester.tap(find.text('Weiter'));
      await tester.pumpAndSettle();
    }

    await next('+491700000000');
    expect(find.text('Der Code steht in der Telegram-App auf deinem Handy'), findsOneWidget);
    await next('11111');
    expect(find.text('Der Code ist falsch.'), findsOneWidget);
    await next('22222');
    expect(find.textContaining('zusätzlichen Passwort geschützt'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).obscureText, isTrue);
    expect(sent, [{'phone_number': '+491700000000'}, {'code': '11111'}, {'code': '22222'}]);
  });

  testWidgets('Scheitert ein Anmeldeweg, geht es mit dem nächsten weiter', (tester) async {
    final started = <String>[];
    await connect(tester, 'telegram', MockClient((r) async {
      final path = r.url.path.split('/v3/').last;
      if (path == 'whoami') return json({'logins': []});
      if (path == 'login/flows') return json({'flows': [{'id': 'phone'}, {'id': 'qr'}]});
      started.add(path);
      return json({'errcode': 'X', 'error': 'Telegram requires setting up a login email, please log in with a QR code instead'}, 400);
    }));
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Try another way'));
    await tester.pumpAndSettle();
    expect(started, ['login/start/phone', 'login/start/phone', 'login/start/qr']);
  });

  testWidgets('Messenger: Bild zum Abtippen, und eine Auswahl geht im Original zurück', (tester) async {
    language = 'de';
    Object? sent;
    const pixel = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';
    await connect(tester, 'facebook', MockClient((r) async {
      final path = r.url.path.split('/v3/').last;
      if (path == 'login/flows') return json({'flows': [{'id': 'facebook'}, {'id': 'messenger-lite-android'}]});
      if (path == 'login/start/messenger-lite-android') {
        return json(input('captcha', [{'id': 'captcha_code', 'type': 'captcha_code', 'name': 'Captcha code'}],
            text: 'Facebook requires solving a captcha',
            attachments: [{'type': 'm.image', 'filename': 'c.png', 'content': pixel, 'info': {'mimetype': 'image/png'}}]));
      }
      if (path.endsWith('captcha/user_input')) {
        return json(input('history', [{'id': 'history', 'type': 'select', 'name': 'Encrypted chat history',
            'options': ['Restore encrypted chat history', 'Skip']}]));
      }
      if (path.endsWith('history/user_input')) sent = jsonDecode(r.body);
      return json({'login_id': 'L', 'step_id': 'e', 'type': 'user_input', 'user_input': {'fields': []}});
    }));
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('Zeichen im Bild'), findsOneWidget);
    await tester.tap(find.text('Weiter'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownMenu<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Überspringen').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Weiter'));
    await tester.pumpAndSettle();
    expect(sent, {'history': 'Skip'});
  });

  testWidgets('Was der Server nicht kennt oder nicht eingeschaltet hat, ist kein Fehler', (tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    addTearDown(tester.view.reset);
    var chats = 0;
    final client = MockClient((r) async => switch (r.url.pathSegments[2]) {
          'facebook' => http.Response('', 404),
          'telegram' || 'signal' => http.Response('', 502),
          _ => json({'logins': []}),
        });
    Future<void> show() async {
      await tester.pumpWidget(MaterialApp(
          home: NetworksPage(
              key: UniqueKey(), api: Api(session, client), onLogout: () {}, chatsLeft: (_, _) => chats, changes: const Stream.empty())));
      await tester.pumpAndSettle();
    }

    await show();
    expect(find.text('Your server doesn\'t know this network yet. Update it first.'), findsOneWidget);
    expect(find.textContaining('scripts/network.sh on telegram'), findsOneWidget);
    expect(find.text('The server reported an error (502).'), findsOneWidget, reason: 'Signal läuft immer, das ist ein Ausfall');
    chats = 3;
    await show();
    expect(find.text('The server reported an error (502).'), findsNWidgets(2), reason: 'mit Chats war Telegram schon an');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Verlangt Discord etwas in seiner App, steht der Grund da statt „neu verbinden“', (tester) async {
    tester.view.physicalSize = const Size(1200, 8000);
    addTearDown(tester.view.reset);
    language = 'de';
    var state = <String, Object?>{
      'state_event': 'BAD_CREDENTIALS',
      'user_action': 'OPEN_NATIVE',
      'error': 'dc-require-agreements',
      'message': 'Discord updated their terms and policies. Please open the Discord app to review them.',
    };
    final client = MockClient((r) async =>
        json({'logins': [if (r.url.pathSegments[2] == 'discord') {'id': '1', 'name': 'ben', 'state': state}]}));
    Future<void> show() async {
      await tester.pumpWidget(MaterialApp(
          home: NetworksPage(
              key: UniqueKey(), api: Api(session, client), onLogout: () {}, chatsLeft: (_, _) => 0, changes: const Stream.empty())));
      await tester.pumpAndSettle();
    }

    final others = networkStyles.length - 1;
    await show();
    expect(find.text('Discord hat seine Bedingungen geändert. Öffne die Discord-App und stimme ihnen zu.'), findsOneWidget);
    expect(find.text('Verbinden'), findsNWidgets(others), reason: 'neu verbinden hilft hier nicht');
    expect(find.text('Trennen'), findsOneWidget);
    state = {'state_event': 'BAD_CREDENTIALS', 'user_action': 'RELOGIN', 'message': 'Please log in to your Discord account again.'};
    await show();
    expect(find.text('Verbindung unterbrochen. Bitte neu verbinden.'), findsOneWidget);
    expect(find.text('Verbinden'), findsNWidgets(others + 1));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Ist die Seite nicht zu sehen, fragt sie die Bridges selten', (tester) async {
    var asked = 0;
    final client = MockClient((r) async {
      asked++;
      return json({'logins': [if (r.url.pathSegments[2] == 'whatsapp') {'id': '1', 'name': 'a', 'state': {'state_event': 'CONNECTING'}}]});
    });
    Future<int> during(Duration time, {required bool active}) async {
      await tester.pumpWidget(MaterialApp(
          home: NetworksPage(
              api: Api(session, client), onLogout: () {}, chatsLeft: (_, _) => 0, changes: const Stream.empty(), active: active)));
      asked = 0;
      for (var t = Duration.zero; t < time; t += const Duration(seconds: 2)) {
        await tester.pump(const Duration(seconds: 2));
      }
      return asked ~/ networkStyles.length;
    }

    expect(await during(const Duration(minutes: 9), active: false), lessThanOrEqualTo(1));
    expect(await during(const Duration(minutes: 1), active: true), greaterThan(8), reason: 'beim Verbinden ändert sich der Stand schnell');
    await during(const Duration(minutes: 5), active: true);
    expect(await during(const Duration(minutes: 5), active: true), lessThan(15), reason: 'hängt es, wird es seltener');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Discord: Server lassen sich einzeln dazuholen und wieder entfernen', (tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    addTearDown(tester.view.reset);
    final on = {'*2'};
    final calls = <String>[];
    final client = MockClient((r) async {
      final [_, _, net, version, ...path] = r.url.pathSegments;
      if (net != 'discord') return json({'logins': []});
      if (version == 'v3') return json({'logins': [{'id': '1', 'name': 'ben', 'state': {'state_event': 'CONNECTED'}}]});
      expect(r.url.queryParameters['user_id'], me);
      if (path.length == 1) {
        return json({'guilds': [for (final (id, name) in [('*1', 'Verein'), ('*2', 'Arbeit')]) {'id': id, 'name': name, 'bridged': on.contains(id)}]});
      }
      calls.add('${r.method} ${path.last}');
      r.method == 'POST' ? on.add(path.last) : on.remove(path.last);
      return r.method == 'POST' ? json(null, 201) : http.Response('', 204);
    });
    await tester.pumpWidget(MaterialApp(
        home: NetworksPage(api: Api(session, client), onLogout: () {}, chatsLeft: (_, _) => 0, changes: const Stream.empty())));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose servers'));
    await tester.pumpAndSettle();
    List<(String, bool)> shown() => [
          for (final s in tester.widgetList<SwitchListTile>(find.byType(SwitchListTile))) ((s.title! as Text).data!, s.value)
        ];
    expect(shown(), [('Arbeit', true), ('Verein', false)]);
    await tester.tap(find.text('Verein'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Arbeit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(calls, ['POST *1'], reason: 'erst nach der Rückfrage');
    await tester.tap(find.text('Arbeit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(calls, ['POST *1', 'DELETE *2']);
    expect(shown(), [('Arbeit', false), ('Verein', true)]);
    await tester.pumpWidget(const SizedBox());
  });

  test('Eine Gruppe ohne Namen schickt auch keinen', () async {
    final bodies = <Object?>[];
    final api = Api(session, MockClient((r) async {
      bodies.add(jsonDecode(r.body));
      return json({'mxid': '!neu'});
    }));
    expect(await api.createGroup('facebook', null, ['1', '2']), '!neu');
    await api.createGroup('telegram', 'Chor', ['1']);
    expect(bodies, [
      {'type': 'group', 'participants': ['1', '2']},
      {'type': 'group', 'name': {'name': 'Chor'}, 'participants': ['1']},
    ]);
  });

  group('Umfragen', () {
    Event poll(Room room) => Event(
        content: {
          'msgtype': 'm.text',
          'body': 'Wann?',
          'org.matrix.msc3381.poll.start': {
            'max_selections': 1,
            'question': {'org.matrix.msc1767.text': 'Wann?'},
            'answers': [
              {'id': 'fr', 'org.matrix.msc1767.text': 'Freitag'},
              {'id': 'sa', 'org.matrix.msc1767.text': 'Samstag'},
            ],
          },
        },
        type: EventTypes.Message,
        eventId: EventId('\$poll'),
        senderId: UserId('@telegram_1:example.org'),
        status: EventStatus.synced,
        originServerTs: DateTime(2026, 12, 28),
        room: room);

    Future<void> show(WidgetTester tester, Event e) async {
      final timeline = Timeline(room: e.room, chunk: TimelineChunk(events: [e]));
      addTearDown(timeline.cancelSubscriptions);
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(body: PollContent(event: e, poll: Poll.of(e)!, timeline: timeline, color: Colors.black))));
      await tester.pumpAndSettle();
    }

    testWidgets('zeigen bei Telegram, was das Netzwerk zählt', (tester) async {
      final room = _Room('telegram', features: {'poll': 2, 'poll_results_api': true});
      var mine = 'fr', asked = 0;
      PollCounter.of[room.client] = PollCounter(Api(session, MockClient((r) async {
        expect(r.url.pathSegments, ['_a11', 'connect', 'telegram', 'v3', 'poll_results', '\$poll']);
        asked++;
        return json({'closed': false, 'total_voters': 12, 'answers': [
          {'id': 'fr', 'voters': mine == 'fr' ? 9 : 8, 'chosen': mine == 'fr'},
          {'id': 'sa', 'voters': mine == 'sa' ? 4 : 3, 'chosen': mine == 'sa'},
        ]});
      })));
      final e = poll(room);
      await show(tester, e);
      expect(find.text('9'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      mine = 'sa';
      await tester.tap(find.text('Samstag'));
      await tester.pump();
      expect(room.sent.single['org.matrix.msc3381.poll.response'], {'answers': ['sa']});
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('4'), findsOneWidget);
      expect(asked, 2);
      await show(tester, e);
      expect(asked, 2, reason: 'beim Blättern nicht jedes Mal neu fragen');
    });

    testWidgets('sind bei Discord nur zum Ansehen', (tester) async {
      final room = _Room('discord', features: {'poll_results_api': true});
      PollCounter.of[room.client] = PollCounter(Api(session, MockClient((r) async => json({'errcode': 'X', 'error': 'x'}, 500))));
      await show(tester, poll(room));
      await tester.tap(find.text('Samstag'));
      await tester.pump();
      expect(room.sent, isEmpty);
      expect(find.text('Select one answer'), findsNothing);
      expect(find.text('0'), findsNWidgets(2));
    });

    testWidgets('halten beim Erstellen die Grenzen des Netzwerks ein', (tester) async {
      Object? result;
      await tester.pumpWidget(MaterialApp(
          home: Builder(
              builder: (c) => TextButton(
                  onPressed: () async => result = await showDialog<Object>(
                      context: c, builder: (_) => const PollDialog(most: 3, length: 5, onlyMultiple: true)),
                  child: const Text('los')))));
      await tester.tap(find.text('los'));
      await tester.pumpAndSettle();
      expect(find.byType(SwitchListTile), findsNothing);
      for (var i = 0; i < 4; i++) {
        await tester.enterText(find.byType(TextField).at(i), ['Wann?', 'Montag', 'Di', 'Mi'][i]);
        await tester.pumpAndSettle();
      }
      expect(find.byType(TextField), findsNWidgets(4));
      await tester.tap(find.text('Send'));
      await tester.pumpAndSettle();
      final p = result! as ({String question, List<String> answers, bool multiple});
      expect((p.question, p.answers.join('|'), p.multiple), ('Wann?', 'Monta|Di|Mi', true));
    });
  });
}
