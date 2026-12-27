import 'dart:convert';

import 'package:a11chats/api.dart';
import 'package:a11chats/core/background.dart';
import 'package:a11chats/core/push.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:matrix/matrix.dart';
// ignore: implementation_imports
import 'package:matrix/src/utils/cached_stream_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _offer = {'project': 'p', 'sender': '1', 'app': 'a', 'key': 'k', 'gateway': 'http://127.0.0.1:8008/_matrix/push/v1/notify'};

class _Client extends Fake implements Client {
  final log = <String>[];
  var pushers = <Pusher>[];
  var online = true;
  @override
  final onSyncStatus = CachedStreamController<SyncStatusUpdate>();
  @override
  Future<void>? firstSyncReceived = Future.value();
  @override
  List<Room> get rooms => [];
  @override
  String? get deviceName => 'Test';
  @override
  bool isLogged() => true;
  @override
  set backgroundSync(bool on) => log.add('verbunden=$on');
  @override
  Future<void> abortSync() async => log.add('getrennt');
  @override
  Future<void> oneShotSync({Duration? timeout}) async {
    log.add('abgeholt');
    onSyncStatus.add(SyncStatusUpdate(online ? SyncStatus.finished : SyncStatus.error));
  }

  @override
  Future<List<Pusher>?> getPushers() async => pushers;
  @override
  Future<void> postPusher(Pusher pusher, {bool? append}) async => pushers.add(pusher);
  @override
  Future<void> deletePusher(PusherId pusher) async => pushers.removeWhere((p) => p.pushkey == pusher.pushkey);
}

class _Background extends Fake implements Background {
  @override
  Future<void> settle() async {}
  @override
  bool sending = false;
  @override
  DateTime? sendingMoved;
}

void main() {
  const channel = MethodChannel('a11chats/device');
  late _Client client;
  late SharedPreferences prefs;
  late List<String> calls;
  late Connection connection;
  late _Background background;

  /// [offer] ist die Antwort des Servers, [arrives] sagt, ob das Testsignal ankommt.
  Future<void> open(WidgetTester tester,
      {Map<String, String>? offer = _offer, String? id = 'FID', bool arrives = true, Map<String, Object> saved = const {}}) async {
    SharedPreferences.setMockInitialValues(saved);
    prefs = await SharedPreferences.getInstance();
    client = _Client();
    calls = [];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (c) async {
      calls.add(c.method == 'hold' ? 'hold=${(c.arguments as Map)['on']}' : c.method);
      return c.method == 'registerPush' ? id : null;
    });
    final api = Api(Session(Uri.parse('https://chat.example.org'), '@a:example.org', 't'), MockClient((r) async {
      if (r.method == 'POST') {
        if (arrives) await connection.wake();
        return http.Response('{"sent": true}', 200);
      }
      return offer == null ? http.Response('{"errcode": "M_UNRECOGNIZED"}', 404) : http.Response(jsonEncode(offer), 200);
    }));
    connection = Connection(client, prefs, api, background = _Background());
    final started = connection.start();
    await tester.pump(const Duration(seconds: 31));
    await started;
  }

  Future<void> state(WidgetTester tester, List<AppLifecycleState> states) async {
    for (final s in states) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pump();
  }

  const away = [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused];
  const back = [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed];

  Future<void> end(WidgetTester tester) async {
    await connection.stop();
    await tester.pump(const Duration(minutes: 1));
    debugDefaultTargetPlatformOverride = null;
  }

  testWidgets('Ohne Angebot des Servers bleibt die eigene Verbindung und Google außen vor', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await state(tester, [AppLifecycleState.resumed]);
    await open(tester, offer: null);
    expect((connection.ready, connection.offered), (false, false));
    expect(calls, ['startBackground']);
    await state(tester, away);
    await tester.pump(const Duration(minutes: 1));
    expect(client.log, isEmpty);
    await state(tester, back);
    await end(tester);
  });

  testWidgets('Solange noch Bilder rausgehen, bleibt die App im Hintergrund wach', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await state(tester, [AppLifecycleState.resumed]);
    await open(tester);
    background.sending = true;
    await state(tester, away);
    await tester.pump(const Duration(minutes: 5));
    expect(calls.last, 'hold=true');
    background.sending = false;
    await tester.pump(const Duration(seconds: 16));
    expect(calls.last, 'hold=false');
    await state(tester, back);
    await end(tester);
  });

  testWidgets('Mit Push endet die Verbindung im Hintergrund, ein Signal holt neue Nachrichten ab', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await state(tester, [AppLifecycleState.resumed]);
    await open(tester);
    expect((connection.ready, connection.problem), (true, false));
    expect(calls, ['startBackground', 'registerPush', 'pauseBackground']);
    expect(client.pushers.single.pushkey, 'FID');
    expect(client.pushers.single.data.format, 'event_id_only');

    await state(tester, away);
    expect(calls.last, 'hold=true');
    await tester.pump(const Duration(seconds: 16));
    expect(client.log, ['getrennt']);
    expect(calls.last, 'hold=false');

    // Dass vorher alles abgeholt war, darf das Signal nicht überflüssig machen.
    client.onSyncStatus.add(const SyncStatusUpdate(SyncStatus.finished));
    client.log.clear();
    expect(await connection.wake(), isTrue);
    expect(client.log.where((l) => l == 'abgeholt').length, 1);

    client.log.clear();
    await state(tester, back);
    expect(client.log, contains('verbunden=true'));
    client.log.clear();
    expect(await connection.wake(), isTrue);
    expect(client.log, isEmpty, reason: 'Offen ist die App ohnehin verbunden');
    await end(tester);
    expect(connection.ready, isFalse);
  });

  testWidgets('Kommt das Testsignal nicht an, bleibt die eigene Verbindung', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await state(tester, [AppLifecycleState.resumed]);
    await open(tester, arrives: false);
    expect((connection.ready, connection.problem), (false, true));
    expect(calls, isNot(contains('pauseBackground')));
    await end(tester);
  });

  testWidgets('Funktioniert Push später nicht mehr, übernimmt wieder die eigene Verbindung', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await state(tester, [AppLifecycleState.resumed]);
    await open(tester, arrives: false, saved: {'pushReady': true, 'pushDevice': 'FID'});
    expect(connection.ready, isFalse);
    expect(calls, contains('startBackground'));
    expect(client.log.last, 'verbunden=true');
    expect(client.pushers, isEmpty);
    await end(tester);
  });

  testWidgets('Ohne Google-Dienste und nach dem Ausschalten gilt die eigene Verbindung', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await state(tester, [AppLifecycleState.resumed]);
    await open(tester, id: null);
    expect(connection.ready, isFalse);
    await connection.stop();

    await open(tester);
    expect(connection.ready, isTrue);
    await connection.setWanted(false);
    expect(connection.ready, isFalse);
    expect(client.pushers, isEmpty);
    expect(calls, containsAllInOrder(['startBackground', 'unregisterPush']));
    await end(tester);
  });

  testWidgets('Ist der Server beim Signal nicht erreichbar, versucht es die App weiter', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await state(tester, [AppLifecycleState.resumed]);
    await open(tester);
    await state(tester, away);
    client.online = false;
    bool? result;
    connection.wake().then((ok) => result = ok).ignore();
    await tester.pump(const Duration(seconds: 5));
    expect(result, isNull);
    client.online = true;
    await tester.pump(const Duration(seconds: 2));
    expect(result, isTrue, reason: 'Es versucht weiter, bis der Server wieder da ist');
    expect(client.log.where((l) => l == 'abgeholt').length, greaterThan(1));
    await state(tester, back);
    await end(tester);
  });

  test('Nach längerer Zeit offline zählt alles seit dem letzten Abholen als neu', () {
    final room = Room(id: const RoomId('!a:example.org'), client: Client('t', database: _NoDatabase()));
    Event event(Duration ago) => Event(
        content: {'msgtype': 'm.text', 'body': 'x'},
        type: EventTypes.Message,
        eventId: const EventId(r'$1'),
        senderId: const UserId('@b:example.org'),
        originServerTs: DateTime.now().subtract(ago),
        room: room);
    expect(Background.isFresh(event(const Duration(minutes: 5))), isTrue);
    expect(Background.isFresh(event(const Duration(hours: 2))), isFalse);
    final since = DateTime.now().subtract(const Duration(hours: 3));
    expect(Background.isFresh(event(const Duration(hours: 2)), since: since), isTrue);
    expect(Background.isFresh(event(const Duration(hours: 4)), since: since), isFalse);
  });
}

class _NoDatabase extends Fake implements DatabaseApi {}
