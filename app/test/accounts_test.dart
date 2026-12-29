// ignore_for_file: invalid_use_of_internal_member
import 'dart:convert';

import 'package:a11chats/api.dart';
import 'package:a11chats/chats/chats_page.dart';
import 'package:a11chats/chats/new_chat_page.dart';
import 'package:a11chats/connect_page.dart';
import 'package:a11chats/core/account.dart';
import 'package:a11chats/core/accounts.dart';
import 'package:a11chats/core/health.dart';
import 'package:a11chats/core/imports.dart';
import 'package:a11chats/core/networks.dart';
import 'package:a11chats/networks_page.dart';
import 'package:a11chats/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart' hide Visibility;
import 'package:shared_preferences/shared_preferences.dart';

/// Mehrere Konten im selben Netzwerk.
const home = '491700001111', work = '491700002222';
final session = Session(Uri.parse('https://example.org'), '@me:example.org', 'token');

Account account(String id, [String state = 'CONNECTED']) => Account(login(id, state));
Map<String, dynamic> login(String id, [String state = 'CONNECTED']) =>
    {'id': id, 'name': '+$id', 'state': {'state_event': state}};
http.Response json(Object? body) => http.Response(jsonEncode(body), 200);

void main() {
  late SharedPreferences prefs;
  late _Client client;
  setUpAll(initializeDateFormatting);
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    client = _Client();
  });

  Room room(String id, {String net = 'whatsapp', String? login, String? partner, String name = 'Anna'}) {
    final r = Room(id: RoomId(id), client: client, membership: Membership.join);
    void state(String type, String key, Map<String, Object?> content) => r.setState(StrippedStateEvent(
        type: type, content: content, senderId: UserId('@${net}bot:example.org'), stateKey: key));
    state('m.bridge', 'x', {
      'bridgebot': '@${net}bot:example.org',
      'channel': {'id': 'c', 'fi.mau.receiver': ?login},
    });
    state(EventTypes.RoomName, '', {'name': name});
    client.rooms.add(r);
    if (partner != null) {
      final direct = {...?client.accountData['m.direct']?.content};
      direct[partner] = [...?(direct[partner] as List?), id];
      client.accountData['m.direct'] = BasicEvent(type: 'm.direct', content: direct);
    }
    return r;
  }

  test('Das Konto steht nur dabei, wenn es im Netzwerk mehrere gibt, auch nach einem Neustart', () {
    final accounts = Accounts.of[client] = Accounts(prefs);
    final a = room('!a', login: home), old = room('!alt'), s = room('!s', net: 'signal', login: home);
    expect(accounts.set('whatsapp', [account(home)]), isTrue);
    expect((a.login, a.accountName, a.networkName), (home, null, 'WhatsApp'));
    expect(accounts.set('whatsapp', [account(home), account(work)]), isTrue);
    expect(accounts.set('whatsapp', [account(home), account(work)]), isFalse);
    Accounts.of[client] = Accounts(prefs);
    expect(a.networkName, 'WhatsApp (+$home)');
    expect((old.login, old.networkName, s.networkName), (null, 'WhatsApp', 'Signal'));
    expect((shortAccount('+$home'), shortAccount('ben.muster')), ('…1111', 'ben.muster'));
  });

  test('Filter, übrige Chats und Direktchats halten die Konten auseinander', () {
    const anna = '@whatsapp_1:example.org';
    final a = room('!a', login: home, partner: anna), b = room('!b', login: work, partner: anna);
    final group = room('!g', login: work), old = room('!alt');
    List<Room> on(Set<String> f) => filterRooms(client.rooms, filters: f);
    expect(on({'net:whatsapp/$home'}), [a]);
    expect(on({'net:whatsapp/$work'}).toSet(), {b, group});
    expect(on({'net:whatsapp'}), hasLength(4));
    expect(chatsWithout(client.rooms, 'whatsapp', [account(home), account(work)]), 0);
    expect(chatsWithout(client.rooms, 'whatsapp', [account(home)]), 2);
    expect(chatsWithout(client.rooms, 'whatsapp', []), 4);
    expect(chatsWithout(client.rooms, 'signal', []), 0);
    expect(group.directWith(anna), b, reason: 'nicht über das andere Konto schreiben');
    expect(old.directWith(anna), isNotNull);
    expect(group.directWith('@whatsapp_2:example.org'), isNull);
  });

  test('Fällt eines von zwei Konten aus, steht da welches', () async {
    final h = Health(Api(session, MockClient((_) async => json({}))), prefs, accounts: Accounts(prefs));
    await h.report('whatsapp', [account(home), account(work, 'BAD_CREDENTIALS')]);
    expect(h.down, ['whatsapp/$work']);
    expect(h.describe(h.down.single), startsWith('WhatsApp (+$work) is disconnected.'));
    await h.report('whatsapp', [account(home, 'BAD_CREDENTIALS'), account(work, 'BAD_CREDENTIALS')]);
    expect(h.down, hasLength(2));
    await h.report('whatsapp', [account(home, 'BAD_CREDENTIALS')]);
    expect(h.describe(h.down.single), startsWith('WhatsApp is disconnected.'));
  });

  group('Netzwerke', () {
    late List<Map<String, dynamic>> logins;
    late List<String> posted;
    late bool separate;
    late Imports imports;
    Future<void> show(WidgetTester t, {int left = 0}) async {
      t.view.physicalSize = const Size(1200, 5000);
      addTearDown(t.view.reset);
      posted = [];
      final http = MockClient((r) async {
        if (r.url.path.endsWith('/import')) return json({'networks': {}, if (separate) 'accounts': true});
        if (r.method == 'POST') posted.add(r.url.pathSegments.skip(2).join('/'));
        if (r.url.path.endsWith('/flows')) return json({'flows': []});
        return json({'logins': r.url.pathSegments[2] == 'whatsapp' ? logins : []});
      });
      imports = Imports(session, http);
      await t.pumpWidget(MaterialApp(
          home: NetworksPage(
              api: Api(session, http), onLogout: () {}, chatsLeft: (n, _) => n == 'whatsapp' ? left : 0,
              changes: const Stream.empty(), imports: imports)));
      await t.pumpAndSettle();
    }

    Future<void> close(WidgetTester t) async {
      await t.pumpWidget(const SizedBox());
      imports.dispose();
    }

    testWidgets('zeigen jedes Konto mit eigenem Stand und trennen genau das gewählte', (t) async {
      logins = [login(home), login(work, 'BAD_CREDENTIALS'), login('491700003333')];
      separate = true;
      await show(t);
      expect(find.text('Connected as +$home'), findsOneWidget);
      expect(find.text('+$work: Connection lost. Please connect again.'), findsOneWidget);
      expect(find.text('WhatsApp'), findsOneWidget);
      await t.tap(find.text('Disconnect').last);
      await t.pumpAndSettle();
      expect(find.text('Disconnect WhatsApp (+491700003333)?'), findsOneWidget);
      await t.tap(find.text('Disconnect').last);
      await t.pumpAndSettle();
      expect(posted, ['whatsapp/v3/logout/491700003333']);
      await close(t);
    });

    testWidgets('zeigen kurz einen Haken, sobald ein Konto verbunden ist, aber nicht beim Öffnen', (t) async {
      final check = find.byIcon(Icons.check_rounded);
      logins = [login(home, 'BAD_CREDENTIALS')];
      await show(t);
      expect(check, findsNothing);
      logins = [login(home), login(work)];
      await t.pump(const Duration(minutes: 1));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(check, findsOneWidget);
      expect(find.text('Disconnect'), findsNWidgets(2));
      await t.pump(const Duration(seconds: 2));
      await t.pumpAndSettle();
      expect(check, findsNothing);

      // Fällt das erste Konto weg, bleibt der Eintrag mit dem Logo stehen.
      logins = [login(work)];
      await t.pump(const Duration(minutes: 1));
      await t.pumpAndSettle();
      expect(find.text('Disconnect'), findsOneWidget);
      expect(find.text('WhatsApp'), findsOneWidget);
      await close(t);
    });

    testWidgets('bieten ein weiteres Konto erst an, wenn eines verbunden ist', (t) async {
      separate = true;
      logins = [];
      await show(t);
      expect(find.text('Add another account'), findsNothing);
      await close(t);
      logins = [login(home)];
      await show(t);
      await t.tap(find.text('Add another account'));
      await t.pumpAndSettle();
      expect(find.byType(ConnectPage), findsOneWidget);
      await close(t);
    });

    testWidgets('warten, bis die Chats eines getrennten Kontos weg sind', (t) async {
      separate = true;
      logins = [login(home)];
      await show(t, left: 5);
      expect(find.textContaining('5 left'), findsOneWidget);
      expect(find.text('Add another account'), findsNothing);
      await close(t);
    });

    testWidgets('verlangen bei einem älteren Server zuerst ein Update', (t) async {
      separate = false;
      logins = [login(home)];
      await show(t);
      await t.tap(find.text('Add another account'));
      await t.pumpAndSettle();
      expect(find.byType(ConnectPage), findsNothing);
      expect(find.textContaining('Update it first'), findsOneWidget);
      await close(t);
    });
  });

  testWidgets('Ein neuer Chat läuft über das gewählte Konto', (t) async {
    final asked = <String>[];
    final service = _Service(client, prefs, Api(session, MockClient((r) async {
      final path = r.url.pathSegments.skip(4).join('/');
      if (path == 'whoami') return json({'logins': r.url.pathSegments[2] == 'whatsapp' ? [login(home), login(work)] : []});
      if (path == 'capabilities') return json({'resolve_identifier': {}});
      asked.add('$path ${r.url.queryParameters['login_id']}');
      if (path == 'contacts') return json({'contacts': []});
      return json({'dm_room_mxid': '!neu'});
    })));
    await t.pumpWidget(MaterialApp(home: NewChatPage(account: service)));
    await t.pumpAndSettle();
    await t.tap(find.text('WhatsApp (+$work)'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '+491719999999');
    await t.pumpAndSettle();
    await t.tap(find.text('Chat with +491719999999'));
    await t.pump();
    expect(asked, ['contacts $home', 'contacts $work', 'create_dm/+491719999999 $work']);
  });

  testWidgets('Die Chatliste zeigt das Konto und lässt sich danach filtern', (t) async {
    t.view
      ..physicalSize = const Size(700, 1000)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final service = _Service(client, prefs, Api(session, MockClient((r) async => json({}))));
    room('!a', login: home, name: 'Anna');
    room('!b', login: work, name: 'Ein Chat mit einem wirklich sehr langen Namen, der nicht in die Zeile passt');
    room('!s', net: 'signal', login: 'x', name: 'Sven');
    await t.pumpWidget(MaterialApp(
        home: Scaffold(body: ChatsPage(account: service, theme: ThemeSettings(prefs), onOpenNetworks: () {}))));
    await t.pump();
    expect(find.text('…1111'), findsNothing);
    await service.health.report('whatsapp', [account(home), account(work)]);
    await t.pump();
    expect(t.takeException(), isNull);
    expect((find.text('…1111').evaluate().length, find.text('…2222').evaluate().length), (1, 1));
    expect(find.widgetWithText(FilterChip, 'WhatsApp'), findsNothing);
    await t.tap(find.widgetWithText(FilterChip, 'WhatsApp …1111'));
    await t.pump();
    expect(find.text('Anna'), findsOneWidget);
    expect(find.text('Sven'), findsNothing);
    expect(find.text('…2222'), findsNothing);
    await t.pumpWidget(const SizedBox());
    service.imports.dispose();
    await t.pump(const Duration(minutes: 1));
  });
}

class _Service extends AccountService {
  _Service(super.client, super.prefs, this.api);
  @override
  final Api api;
}

class _Client extends Client {
  _Client() : super('test', database: _Database()) {
    userID = UserId('@me:example.org');
    homeserver = Uri.parse('https://example.org');
    accessToken = 'token';
  }
  @override
  final List<Room> rooms = [];
}

class _Database extends Fake implements DatabaseApi {}
