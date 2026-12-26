import 'dart:convert';

import 'package:a11chats/api.dart';
import 'package:a11chats/connect_page.dart';
import 'package:a11chats/core/networks.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

final session = Session(Uri.parse('https://chat.example.org'), '@alice:chat.example.org', 'token');

void main() {
  test('Serveradresse wird ergänzt und geprüft', () {
    expect('${parseServer(' chat.example.org ')}', 'https://chat.example.org');
    expect('${parseServer('https://chat.example.org/pfad?x=1')}', 'https://chat.example.org');
    expect('${parseServer('http://localhost:8480')}', 'http://localhost:8480');
    for (final bad in ['', 'http://chat.example.org', 'ftp://x.org', 'a b']) {
      expect(() => parseServer(bad), throwsA(isA<ApiException>()), reason: bad);
    }
  });

  testWidgets('WhatsApp: Nummer eingeben, Code sehen, verbunden', (tester) async {
    final seen = <String>[];
    final client = MockClient((r) async {
      expect(r.headers['Authorization'], 'Bearer token');
      expect(r.url.queryParameters['user_id'], session.userId);
      final path = r.url.path.split('/v3/').last;
      seen.add(path);
      Object reply;
      if (path == 'login/flows') {
        reply = {'flows': [{'id': 'qr'}, {'id': 'phone'}]};
      } else if (path == 'login/start/phone') {
        reply = {'login_id': 'L', 'step_id': 'a.phone', 'type': 'user_input', 'user_input': {
          'fields': [{'id': 'phone_number', 'type': 'phone_number', 'name': 'Phone'}]}};
      } else if (path == 'login/step/L/a.phone/user_input') {
        expect(jsonDecode(r.body), {'phone_number': '+491700000000'});
        reply = {'login_id': 'L', 'step_id': 'a.code', 'type': 'display_and_wait',
          'display_and_wait': {'type': 'code', 'data': 'ABCD-1234'}};
      } else {
        await Future<void>.delayed(const Duration(seconds: 2));
        reply = {'login_id': 'L', 'step_id': 'a.done', 'type': 'complete', 'complete': {}};
      }
      return http.Response(jsonEncode(reply), 200);
    });
    bool? result;
    await tester.pumpWidget(MaterialApp(
        home: Builder(
            builder: (c) => TextButton(
                onPressed: () async => result = await Navigator.of(c).push<bool>(MaterialPageRoute(
                    builder: (_) => ConnectPage(api: Api(session, client), network: networkStyles['whatsapp']!))),
                child: const Text('los')))));
    await tester.tap(find.text('los'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '+491700000000');
    await tester.tap(find.text('Next'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('ABCD-1234'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(result, isTrue);
    expect(seen, isNot(contains(startsWith('login/cancel'))));
  });

  testWidgets('Verbinden klappt auch, wenn beim App-Wechsel die Verbindung abreißt', (tester) async {
    var linked = false;
    final client = MockClient((r) async {
      final path = r.url.path.split('/v3/').last;
      if (path == 'whoami') {
        return http.Response(
            jsonEncode({'logins': [if (linked) {'id': '1', 'state': {'state_event': 'CONNECTED'}}]}), 200);
      }
      if (path == 'login/flows') return http.Response('{"flows": [{"id": "phone"}]}', 200);
      if (path.startsWith('login/start')) {
        return http.Response(
            jsonEncode({'login_id': 'L', 'step_id': 'c', 'type': 'display_and_wait',
              'display_and_wait': {'type': 'code', 'data': 'ABCD-1234'}}), 200);
      }
      await Future<void>.delayed(const Duration(seconds: 1));
      throw http.ClientException('Software caused connection abort');
    });
    bool? result;
    await tester.pumpWidget(MaterialApp(
        home: Builder(
            builder: (c) => TextButton(
                onPressed: () async => result = await Navigator.of(c).push<bool>(MaterialPageRoute(
                    builder: (_) => ConnectPage(api: Api(session, client), network: networkStyles['whatsapp']!))),
                child: const Text('los')))));
    await tester.tap(find.text('los'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 6));
    expect(find.text('ABCD-1234'), findsOneWidget);
    linked = true;
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(result, isTrue);
  });
}
