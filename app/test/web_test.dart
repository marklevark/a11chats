import 'dart:convert';

import 'package:a11chats/api.dart';
import 'package:a11chats/core/device.dart';
import 'package:a11chats/core/link_draft.dart';
import 'package:a11chats/core/server_fetch.dart';
import 'package:a11chats/core/web_version.dart';
import 'package:a11chats/update_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('Klick auf eine Meldung im Browser: öffnen, antworten, gelesen, Netzwerke', () async {
    final d = Device.instance, done = <String>[];
    final subs = [d.opened.listen((r) => done.add('open $r')), d.networks.listen((_) => done.add('networks'))];
    d
      ..onReply = ((room, text) async => done.add('reply $room $text'))
      ..onRead = ((room) async => done.add('read $room'));
    addTearDown(() {
      d
        ..onReply = null
        ..onRead = null;
      for (final s in subs) {
        s.cancel();
      }
    });
    d
      ..clicked('!a:x', '', '')
      ..clicked('!a:x', 'reply', 'Bin da')
      ..clicked('!b:x', 'read', '')
      ..clicked('call-!c:x', 'read', '')
      ..clicked('network-whatsapp', '', '');
    await pumpEventQueue();
    expect(done, unorderedEquals(['open !a:x', 'reply !a:x Bin da', 'read !b:x', 'read !c:x', 'networks']));
  });

  group('Abruf über den eigenen Server', () {
    late List<http.Request> asked;
    ServerFetch through(http.Response Function(http.Request) answer) => ServerFetch(MockClient((r) async {
          asked.add(r);
          return answer(r);
        }));
    setUp(() {
      asked = [];
      ServerFetch.session = () => Session(Uri.parse('https://chat.example.org'), '@a:example.org', 't');
    });
    tearDown(() => ServerFetch.session = null);

    test('Linkvorschau folgt Weiterleitungen, die Adresse steht nur im Inhalt', () async {
      final d = await loadLink('https://kurz.example/x', client: through((r) {
        final url = (jsonDecode(r.body) as Map)['url'];
        return url == 'https://kurz.example/x'
            ? http.Response('', 200, headers: {'x-a11-status': '301', 'x-a11-location': 'https://example.org/seite'})
            : http.Response('<title>Seite</title>', 200, headers: {'x-a11-status': '200', 'x-a11-type': 'text/html'});
      }));
      expect((d!.title, d.url), ('Seite', 'https://kurz.example/x'));
      expect(asked, hasLength(2));
      for (final r in asked) {
        expect('${r.method} ${r.url}', 'POST https://chat.example.org/_synapse/client/a11chats/web');
        expect(r.headers['Authorization'], 'Bearer t');
        expect((jsonDecode(r.body) as Map)['headers'], containsPair('User-Agent', 'WhatsApp/2'));
      }
    });

    test('Lehnt der eigene Server ab, gibt es keine Vorschau', () async {
      for (final status in [200, 403, 404, 502]) {
        final d = await loadLink('https://example.org/x',
            client: through((_) => http.Response('<title>Fehler</title>', status, headers: {'content-type': 'text/html'})));
        expect(d, isNull, reason: '$status');
      }
    });

    test('Kartenbilder kommen per GET, damit der Browser sie aufheben kann', () async {
      final r = await through((_) => http.Response('bild', 200)).get(Uri.parse('https://tile.openstreetmap.org/15/17601/10746.png'));
      expect(r.body, 'bild');
      expect('${asked.single.method} ${asked.single.url}',
          'GET https://chat.example.org/_synapse/client/a11chats/web?z=15&x=17601&y=10746');
    });
  });

  testWidgets('Neue Web-Version auf dem Server: Hinweis zum Neuladen, nicht beim Senden', (tester) async {
    var body = '{"version": "1.0.0"}', status = 200;
    final version = WebVersion(MockClient((_) async => http.Response(body, status)));

    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ReloadLine(version: version, sending: () => true))));
    await version.start();
    await tester.pump();
    expect((version.running, version.available), ('1.0.0', null));
    expect(find.byType(ListTile), findsNothing);

    // Während des Server-Updates antwortet nur der Tunnel.
    (body, status) = ('<html>Bad gateway</html>', 502);
    expect(await version.check(), isFalse);
    expect(version.available, isNull);

    (body, status) = ('{"version": "1.1.0"}', 200);
    expect(await version.check(), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('Version 1.1.0 is available'), findsOneWidget);
    await tester.tap(find.text('Reload'));
    await tester.pump();
    expect(find.textContaining('still being sent'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    version.dispose();
  });
}
