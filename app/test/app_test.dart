import 'dart:async';
import 'dart:convert';

import 'package:a11chats/api.dart';
import 'package:a11chats/chats/chats_page.dart';
import 'package:a11chats/chats/swipe.dart';
import 'package:a11chats/connect_page.dart';
import 'package:a11chats/core/imports.dart';
import 'package:a11chats/core/networks.dart';
import 'package:a11chats/networks_page.dart';
import 'package:a11chats/permissions_page.dart';
import 'package:a11chats/core/updates.dart';
import 'package:a11chats/update_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';

final session = Session(Uri.parse('https://chat.example.org'), '@alice:chat.example.org', 'token');

void main() {
  setUpAll(initializeDateFormatting);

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

  testWidgets('Neu verbinden geht erst, wenn die alten Chats weg sind', (tester) async {
    var left = 3, connected = true;
    final changes = StreamController<void>.broadcast();
    final client = MockClient((r) async {
      if (r.method == 'POST') connected = false;
      final whatsapp = r.url.path.contains('whatsapp');
      return http.Response(
          jsonEncode({
            'login_ids': [if (whatsapp && connected) 'L'],
            'logins': [if (whatsapp && connected) {'id': 'L', 'name': 'Alice', 'state': {'state_event': 'CONNECTED'}}],
          }),
          200);
    });
    await tester.pumpWidget(MaterialApp(
        home: NetworksPage(
            api: Api(session, client),
            onLogout: () {},
            chatsLeft: (id, accounts) => id == 'whatsapp' && accounts.isEmpty ? left : 0,
            changes: changes.stream)));
    await tester.pumpAndSettle();
    VoidCallback? connect() => tester.widgetList<FilledButton>(find.byType(FilledButton)).first.onPressed;
    expect(find.textContaining('Removing old chats'), findsNothing);
    await tester.tap(find.text('Disconnect'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Disconnect').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('3 left'), findsOneWidget);
    expect(connect(), isNull);
    left = 1;
    changes.add(null);
    await tester.pumpAndSettle();
    expect(find.textContaining('1 left'), findsOneWidget);
    await tester.pump(const Duration(minutes: 3));
    expect(connect(), isNotNull, reason: 'hängt es, darf man trotzdem verbinden');
    left = 0;
    changes.add(null);
    await tester.pumpAndSettle();
    expect(find.textContaining('Removing old chats'), findsNothing);
    expect(connect(), isNotNull);
  });

  testWidgets('Import: jedes Netzwerk zeigt seinen eigenen Stand', (tester) async {
    var active = <String, Object>{
      'whatsapp': {'messages': 250, 'chats': 3, 'waiting': 750},
      'signal': {'messages': 40, 'chats': 1, 'waiting': null},
    };
    String? header;
    final client = MockClient((r) async {
      if (r.url.path.endsWith('/import')) {
        header = r.headers['Authorization'];
        return http.Response(jsonEncode({'networks': active}), 200);
      }
      return http.Response(
          jsonEncode({
            'logins': [{'id': 'L', 'name': 'Alice', 'state': {'state_event': 'CONNECTED'}}],
          }),
          200);
    });
    final imports = Imports(session, client);
    await tester.pumpWidget(MaterialApp(
        home: NetworksPage(
            api: Api(session, client),
            onLogout: () {},
            chatsLeft: (_, _) => 0,
            changes: const Stream.empty(),
            imports: imports)));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(header, 'Bearer token');
    // One new message is not an import, a climbing count is.
    expect(find.textContaining('so far'), findsNothing);
    active = {...active, 'signal': {'messages': 41, 'chats': 1, 'waiting': null}};
    await tester.pump(const Duration(seconds: 8));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.textContaining('so far'), findsNothing);
    active = {...active, 'signal': {'messages': 90, 'chats': 1, 'waiting': null}};
    await tester.pump(const Duration(seconds: 8));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('Loading older messages: 250 of about 1,000'), findsOneWidget);
    expect(find.text('Loading older messages: 90 so far'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNWidgets(2));
    expect(describeImports(imports.active), 'Loading older messages: WhatsApp 25 %, Signal 90 messages');
    active = {};
    await tester.pump(const Duration(seconds: 9));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(LinearProgressIndicator), findsNothing);
    imports.dispose();
  });

  testWidgets('Berechtigungen: erklärt, fragt und führt nach der zweiten Absage in die Einstellungen', (tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    addTearDown(tester.view.reset);
    final calls = <String>[];
    var microphone = false, camera = false;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('a11chats/device'), (c) async {
      calls.add(c.method);
      return switch (c.method) {
        'permissions' => {
            'notifications': true,
            'battery': true,
            'contacts': false,
            'microphone': microphone,
            'camera': camera,
            'location': true,
          },
        'askMicrophone' => microphone = true,
        'askCamera' => camera = true,
        'askContacts' => false,
        _ => null,
      };
    });
    await tester.pumpWidget(const MaterialApp(home: PermissionsPage()));
    await tester.pumpAndSettle();
    expect(find.text('Allow'), findsNWidgets(3));
    await tester.tap(find.text('Allow').last);
    await tester.pumpAndSettle();
    expect(calls, contains('askCamera'));
    expect(find.text('Allow'), findsNWidgets(2));
    await tester.tap(find.text('Allow').last);
    await tester.pumpAndSettle();
    expect(find.text('Allow'), findsOneWidget);
    await tester.tap(find.text('Allow'));
    await tester.pumpAndSettle();
    expect(calls, isNot(contains('openSettings')));
    await tester.tap(find.text('Allow'));
    await tester.pumpAndSettle();
    expect(calls, contains('openSettings'));
  });

  testWidgets('Gleich nach der Anmeldung heißt es nicht „Verbindung verloren“', (tester) async {
    Map<String, Object?>? state = {};
    final client = MockClient((r) async => http.Response(
        jsonEncode({
          'logins': [
            if (r.url.path.contains('gmessages')) {'id': 'L', 'name': '', 'state': state}
          ],
        }),
        200));
    await tester.pumpWidget(MaterialApp(
        home: NetworksPage(api: Api(session, client), onLogout: () {}, chatsLeft: (_, _) => 0, changes: const Stream.empty())));
    Future<void> next(int seconds) async {
      await tester.pump(Duration(seconds: seconds));
      await tester.pump();
      await tester.pump();
    }

    await next(0);
    expect(find.text('Connecting …'), findsOneWidget);
    expect(find.textContaining('Connection lost'), findsNothing);
    expect(find.text('Disconnect'), findsOneWidget);
    state = {'state_event': 'TRANSIENT_DISCONNECT', 'error': 'gm-phone-not-responding'};
    await next(5);
    expect(find.textContaining('isn\'t responding'), findsOneWidget);
    state = {'state_event': 'CONNECTED'};
    await next(5);
    expect(find.text('Connected'), findsOneWidget, reason: 'kommt ohne Zutun');
    state = {'state_event': 'BAD_CREDENTIALS'};
    await next(61);
    expect(find.textContaining('Connection lost'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  test('Versionen werden als Zahlen verglichen', () {
    for (final (a, b, newer) in [
      ('0.3.2', '0.3.1', true),
      ('v0.10.0', '0.9.9', true),
      ('1.0', '0.9.9', true),
      ('0.3.1', '0.3.1', false),
      ('0.3', '0.3.0', false),
      ('0.3.0', '0.3.1', false),
    ]) {
      expect(isNewer(a, b), newer, reason: '$a / $b');
    }
  });

  test('Update: nimmt die Datei für den Prozessor des Geräts', () {
    Map<String, dynamic> file(String abi) => {
          'name': 'a11chats-0.4.0-$abi.apk',
          'browser_download_url': 'https://example.org/$abi',
          'size': 5,
          'digest': 'sha256:$abi',
        };
    final j = {'tag_name': 'v0.4.0', 'body': null, 'assets': [file('x86_64'), file('armeabi-v7a'), file('arm64-v8a')]};
    final r = Release.fromJson(j, ['arm64-v8a', 'armeabi-v7a'])!;
    expect((r.version, r.notes, '${r.url}', r.sha256), ('0.4.0', '', 'https://example.org/arm64-v8a', 'arm64-v8a'));
    expect(Release.fromJson(j, ['x86']), isNull);
    expect(Release.fromJson({'tag_name': 'v1', 'assets': <Map<String, dynamic>>[]}, ['x86']), isNull);
  });

  testWidgets('Update: gefunden, angezeigt, ausgeblendet, Fehler verständlich', (tester) async {
    SharedPreferences.setMockInitialValues({});
    const channel = MethodChannel('a11chats/device');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (c) async => switch (c.method) {
          'appInfo' => {'version': '0.3.1', 'abis': ['arm64-v8a']},
          _ => null,
        });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    var status = 200;
    final updates = Updates(MockClient((r) async => r.url.host == 'api.github.com'
        ? http.Response(
            jsonEncode({
              'tag_name': 'v0.4.0',
              'body': 'Neue Suche',
              'assets': [
                {'name': 'a11chats-0.4.0-arm64-v8a.apk', 'browser_download_url': 'https://example.org/a', 'size': 29435476}
              ]
            }),
            status)
        : http.Response('', 500)));
    addTearDown(updates.dispose);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: UpdateLine(updates: updates))));
    expect(find.byType(ListTile), findsNothing);
    await updates.start();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Version 0.4.0 is available'));
    await tester.pumpAndSettle();
    expect(find.text('Installed: 0.3.1'), findsOneWidget);
    expect(find.text('Neue Suche'), findsOneWidget);
    expect(find.text('Update (30 MB)'), findsOneWidget);

    status = 500;
    await updates.check(quiet: true);
    expect((updates.problem, updates.available?.version), (null, '0.4.0'));
    await updates.check();
    expect(updates.problem, contains('try again later'));

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Hide'));
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('Wischen: löst nur weit genug und in erlaubter Richtung aus, scrollen bleibt scrollen', (tester) async {
    final swiped = <DismissDirection>[];
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ListView(children: [
      for (var i = 0; i < 30; i++)
        Swipe(
            direction: DismissDirection.startToEnd,
            threshold: 0.3,
            background: const Icon(Icons.reply),
            onSwipe: (d) async => swiped.add(d),
            child: SizedBox(height: 60, child: Text('Zeile $i'))),
    ]))));
    final row = find.text('Zeile 1');
    await tester.drag(row, const Offset(80, 0));
    await tester.pumpAndSettle();
    expect(swiped, isEmpty, reason: 'zu kurz');
    await tester.drag(row, const Offset(-400, 0));
    await tester.pumpAndSettle();
    expect(swiped, isEmpty, reason: 'falsche Richtung');
    final gesture = await tester.startGesture(tester.getCenter(row));
    // Die erste Bewegung geht in der Schwelle auf, die Zeile folgt erst danach.
    await gesture.moveBy(const Offset(200, 0));
    await gesture.moveBy(const Offset(200, 0));
    await gesture.moveBy(const Offset(200, 0));
    await tester.pump();
    expect(find.byIcon(Icons.reply), findsOneWidget);
    expect(tester.getTopLeft(row).dx, greaterThanOrEqualTo(150));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(swiped, [DismissDirection.startToEnd]);
    expect(find.byIcon(Icons.reply), findsNothing, reason: 'Zeile gleitet zurück');
    expect(tester.getTopLeft(row).dx, 0);
    // Schräg, aber vor allem nach oben: die Liste scrollt, die Zeile bleibt.
    await tester.drag(find.text('Zeile 5'), const Offset(20, -200));
    await tester.pumpAndSettle();
    expect(swiped, hasLength(1));
    expect(find.text('Zeile 1'), findsNothing);
  });

  testWidgets('Chatliste: Filter scrollen mit, die Zeilen folgen genau dem Finger', (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: HeaderList(
                header: const SizedBox(height: 48, child: Text('Filter')),
                itemCount: 50,
                itemBuilder: (_, i) => SizedBox(height: 60, child: Text('Zeile $i'))))));
    final filter = find.text('Filter').hitTestable(), row = find.text('Zeile 8');
    // Beim Ziehen nimmt die Liste keine Tipps an, dann zählt nur die Lage.
    double top() => tester.getTopLeft(find.text('Filter', skipOffstage: false)).dy;
    double y() => tester.getTopLeft(row).dy;
    expect(filter, findsOneWidget);
    expect(tester.getTopLeft(find.text('Zeile 0')).dy, 48);

    final finger = await tester.startGesture(const Offset(300, 500));
    await finger.moveBy(const Offset(0, -30));
    await tester.pump();
    Future<void> follow(double dy) async {
      final before = y();
      await finger.moveBy(Offset(0, dy));
      // Auch in den Bildern danach darf nichts nachrutschen.
      for (var i = 0; i < 15; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(y(), moreOrLessEquals(before + dy), reason: 'Bild $i nach $dy');
      }
    }

    for (var i = 0; i < 10; i++) {
      await follow(-20);
    }
    expect(top(), lessThanOrEqualTo(-48), reason: 'ganz hinausgescrollt');
    for (var i = 0; i < 4; i++) {
      await follow(20);
    }
    expect(top(), 0, reason: 'kommt mitten in der Liste zurück');
    expect(tester.getTopLeft(find.text('Zeile 0', skipOffstage: false)).dy, lessThan(0));
    await finger.up();
    await tester.pumpAndSettle();
    expect(filter, findsOneWidget);
  });
}
