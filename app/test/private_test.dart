import 'dart:convert';

import 'package:a11chats/api.dart';
import 'package:a11chats/chats/bubble.dart';
import 'package:a11chats/chats/chat_actions.dart';
import 'package:a11chats/core/account.dart';
import 'package:a11chats/core/device.dart';
import 'package:a11chats/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart' hide Device;
// ignore: implementation_imports
import 'package:matrix/src/models/timeline_chunk.dart';
import 'package:shared_preferences/shared_preferences.dart';

const anna = '@whatsapp_4915112345678:example.org';

class _Database extends Fake implements DatabaseApi {}

class _Account extends Fake implements AccountService {
  _Account(this.api);
  @override
  final Api api;
}

void main() {
  setUpAll(initializeDateFormatting);

  Room group() {
    final client = Client('test', database: _Database())..userID = UserId('@me:example.org');
    return Room(id: RoomId('!g:example.org'), client: client)
      ..setState(StrippedStateEvent(
          type: 'm.bridge', content: {'bridgebot': '@whatsappbot:example.org'}, senderId: UserId('@whatsappbot:example.org'), stateKey: 'x'));
  }

  test('Privat schreiben geht nur an Personen aus dem Netzwerk', () {
    final g = group();
    expect(canWritePrivately(g, anna), isTrue);
    for (final other in ['@me:example.org', '@whatsappbot:example.org', '@signal_1:example.org']) {
      expect(canWritePrivately(g, other), isFalse, reason: other);
    }
  });

  test('Ein bekannter Direktchat wird geöffnet, sonst ein neuer angelegt', () async {
    final asked = <String>[];
    final api = Api(Session(Uri.parse('https://example.org'), '@me:example.org', 'token'), MockClient((r) async {
      asked.add(r.url.pathSegments.last);
      return http.Response(jsonEncode({'dm_room_mxid': '!new:example.org'}), 200);
    }));
    final opened = <String>[];
    final sub = Device.instance.opened.listen(opened.add);
    addTearDown(sub.cancel);
    final g = group();
    await writePrivately(_Account(api), g, anna);
    await pumpEventQueue();
    expect(asked, [anna]);
    expect(opened, ['!new:example.org']);

    g.client.rooms.add(Room(id: RoomId('!old:example.org'), client: g.client));
    g.client.accountData['m.direct'] = BasicEvent(type: 'm.direct', content: {
      anna: ['!old:example.org']
    });
    await writePrivately(_Account(api), g, anna);
    await pumpEventQueue();
    expect(asked, hasLength(1));
    expect(opened.last, '!old:example.org');
  });

  testWidgets('Ein Tipp auf den Namen, nicht auf den Text, löst aus', (t) async {
    SharedPreferences.setMockInitialValues({});
    final theme = ThemeSettings(await SharedPreferences.getInstance());
    final g = group();
    final e = Event(
        content: {'msgtype': 'm.text', 'body': 'Hallo zusammen'},
        type: EventTypes.Message,
        eventId: EventId('a'),
        senderId: UserId(anna),
        status: EventStatus.synced,
        originServerTs: DateTime(2026, 10, 8, 12),
        room: g);
    final timeline = Timeline(room: g, chunk: TimelineChunk(events: [e]));
    addTearDown(timeline.cancelSubscriptions);
    var taps = 0, menus = 0;
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: MessageBubble(
                event: e,
                timeline: timeline,
                receipts: ReadReceipts(timeline),
                theme: theme,
                first: true,
                showName: true,
                onName: () => taps++,
                onReply: null,
                onActions: () => menus++,
                onOpen: () {},
                onReact: (_, _) {}))));
    final name = find.text(e.senderFromMemoryOrFallback.calcDisplayname());
    await t.tap(find.textContaining('Hallo zusammen', findRichText: true));
    expect(taps, 0);
    await t.tap(name);
    expect(taps, 1);
    await t.longPress(name);
    expect((taps, menus), (1, 1), reason: 'langes Drücken öffnet weiter das Menü');
  });
}
