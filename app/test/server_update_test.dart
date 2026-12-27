import 'dart:convert';

import 'package:a11chats/api.dart';
import 'package:a11chats/core/server_update.dart';
import 'package:a11chats/server_update_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late List<String> calls;
  late Set<String?> tokens;
  late http.Response Function(http.Request) answer;
  late ServerUpdate update;

  http.Response state(String installed, {String? phase, String error = '', bool failed = false}) => http.Response(
      jsonEncode({
        'installed': installed,
        'latest': {'version': '0.6.0', 'notes': 'Neue Suche'},
        'job': phase == null ? null : {'phase': phase, 'version': '0.6.0', 'error': error, 'at': 1},
        'check_failed': failed,
      }),
      200);

  setUp(() {
    calls = [];
    tokens = {};
    update = ServerUpdate(Api(
        Session(Uri.parse('https://chat.example.org'), '@a:example.org', 't'),
        MockClient((r) async {
          calls.add('${r.method} ${r.url.path}${r.url.hasQuery ? '?${r.url.query}' : ''}');
          tokens.add(r.headers['Authorization']);
          return answer(r);
        })));
  });
  tearDown(() {
    update.dispose();
    expect(tokens, {'Bearer t'});
  });

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ServerUpdateRow(update))));
    await tester.pump();
    await tester.pump();
  }

  Future<void> next(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
  }

  testWidgets('Zeile fehlt, wenn der Server es nicht anbietet oder jemand anderem gehört', (tester) async {
    for (final status in [404, 403]) {
      answer = (_) => http.Response('{"errcode": "M_FORBIDDEN"}', status);
      await open(tester);
      expect(find.byType(ListTile), findsNothing);
      await tester.pumpWidget(const SizedBox());
    }
    expect(calls.first, 'GET /_synapse/client/a11chats/update?check=true');
  });

  testWidgets('Ablauf: gefunden, angestoßen, Neustart, fertig', (tester) async {
    answer = (_) => state('0.5.0');
    await open(tester);
    await tester.tap(find.text('Version 0.6.0 is available'));
    await tester.pumpAndSettle();
    expect(find.text('Installed: 0.5.0'), findsOneWidget);
    expect(find.text('Neue Suche'), findsOneWidget);

    answer = (r) => r.method == 'POST' ? http.Response('{}', 200) : state('0.5.0', phase: 'waiting');
    await tester.tap(find.text('Update server'));
    await tester.pump();
    expect(calls.where((c) => c.startsWith('POST')), ['POST /_synapse/client/a11chats/update']);
    expect(find.textContaining('Waiting for the server'), findsOneWidget);
    expect(find.text('Update server'), findsNothing);
    answer = (_) => state('0.5.0', phase: 'backup');
    await next(tester);
    expect(find.text('Making a backup …'), findsOneWidget);
    answer = (_) => state('0.5.0', phase: 'installing');
    await next(tester);
    expect(find.text('Installing …'), findsOneWidget);
    answer = (_) => http.Response('', 502);
    await next(tester);
    expect(find.text('The server is restarting …'), findsOneWidget);
    await next(tester);
    expect(update.problem, isNull, reason: 'der Neustart ist kein Fehler');
    answer = (_) => state('0.6.0', phase: 'done');
    await next(tester);
    expect(find.text('Version 0.6.0'), findsOneWidget);
    expect(find.text('The server was updated.'), findsOneWidget);
    final n = calls.length;
    await tester.pump(const Duration(seconds: 30));
    expect(calls.length, n, reason: 'danach keine Abfragen mehr');
  });

  testWidgets('Fehler sind verständlich, ein neuer Versuch ist möglich', (tester) async {
    answer = (_) => state('0.5.0', phase: 'failed', error: 'nobackup');
    await tester.pumpWidget(MaterialApp(home: ServerUpdatePage(update)));
    await update.load();
    await tester.pump();
    expect(find.textContaining('scripts/backup.sh install'), findsOneWidget);
    expect(find.text('Update server'), findsOneWidget);
    for (final e in ['offline', 'signature', 'backup', 'space', 'manual', 'interrupted', 'broken', 'failed']) {
      answer = (_) => state('0.5.0', phase: 'failed', error: e);
      await update.load();
      expect(update.problem, isNotEmpty);
    }
    answer = (_) => state('0.5.0', failed: true);
    await update.load(check: true);
    expect(update.problem, contains('try again later'));

    // Ein anderes Gerät war schneller.
    answer = (r) => r.method == 'POST' ? http.Response('{"error": "läuft"}', 409) : state('0.6.0', phase: 'done');
    await update.start();
    expect((update.running, update.problem), (true, null));
    await next(tester);
    expect((update.running, update.finished), (false, true));

    answer = (_) => http.Response('{"error": "kaputt"}', 500);
    await update.start();
    expect((update.running, update.problem), (false, 'kaputt'));
  });
}
