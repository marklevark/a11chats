import 'package:a11chats/chats/bubble.dart';
import 'package:a11chats/chats/readers.dart';
import 'package:a11chats/core/account.dart';
import 'package:a11chats/core/incognito.dart';
import 'package:a11chats/core/read_times.dart';
import 'package:a11chats/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart' hide Visibility;
// ignore: implementation_imports
import 'package:matrix/src/models/timeline_chunk.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Who has read what in a group, and reading without telling anyone.
void main() {
  const me = '@me:example.org', anna = '@whatsapp_1:example.org', ben = '@whatsapp_2:example.org', cleo = '@whatsapp_3:example.org';
  const bot = '@whatsappbot:example.org', assistant = '@whatsapp_bot-1:example.org';
  setUpAll(initializeDateFormatting);

  late Client client;
  setUp(() => client = Client('test',
      database: _Database(),
      // Nothing is stored yet. Saving then fails for lack of a key, the setting still counts on this device.
      httpClient: MockClient((_) async => http.Response('{"errcode":"M_NOT_FOUND","error":"Not found"}', 404)))
    ..userID = UserId(me)
    ..homeserver = Uri.parse('https://example.org')
    ..accessToken = 'token');

  _Room group(Map<String, String> receipts) {
    final r = _Room(client, receipts);
    void state(String type, String key, Map<String, Object?> content) =>
        // ignore: invalid_use_of_internal_member
        r.setState(StrippedStateEvent(type: type, content: content, senderId: UserId(bot), stateKey: key));
    state('m.bridge', 'x', {'bridgebot': bot, 'com.beeper.room_type': 'default'});
    for (final (id, name) in [(me, 'Me'), (anna, 'Anna'), (ben, 'Ben'), (cleo, 'Cleo'), (bot, 'Bridge'), (assistant, 'Meta AI')]) {
      state(EventTypes.RoomMember, id, {'membership': 'join', 'displayname': name});
    }
    return r;
  }

  Timeline chat(Room r, List<(String, String)> newestFirst) => Timeline(
      room: r,
      chunk: TimelineChunk(events: [
        for (final (i, (id, sender)) in newestFirst.indexed)
          Event(
              content: {'msgtype': 'm.text', 'body': 'Text $id'},
              type: EventTypes.Message,
              eventId: EventId(id),
              senderId: UserId(sender),
              status: EventStatus.synced,
              originServerTs: DateTime(2026, 12, 31, 12, 30 - i),
              room: r),
      ]));

  test('A group message only counts as read once everyone has read it', () {
    final t = chat(group({anna: r'$c', ben: r'$b', assistant: r'$c'}), [(r'$c', me), (r'$b', me), (r'$x', cleo), (r'$a', me)]);
    final r = ReadReceipts(t);
    Event e(String id) => t.events.firstWhere((x) => x.eventId == id);
    expect(r.readers(e(r'$c')), [anna], reason: 'one of three');
    expect(r.read(e(r'$c')), isFalse);
    expect(r.readers(e(r'$b')), [anna, ben]);
    expect(r.read(e(r'$b')), isFalse);
    // Cleo sent no receipt, but wrote something after it.
    expect(r.readers(e(r'$a')), [anna, ben, cleo]);
    expect(r.read(e(r'$a')), isTrue);
    // Everyone appears once, at the last own message they have read.
    expect([for (final x in t.events) r.here(x)], [[anna], [ben], <String>[], [cleo]]);
    final late = DateTime.fromMillisecondsSinceEpoch(1798700000000);
    expect(r.readAt(e(r'$c'), anna), (time: late, exact: true));
    expect(r.readAt(e(r'$a'), anna), (time: late, exact: false), reason: 'maybe earlier');
    expect(r.readAt(e(r'$a'), cleo), (time: e(r'$x').originServerTs, exact: false));
    expect(r.readAt(e(r'$c'), cleo), isNull);
    t.cancelSubscriptions();
  });

  test('Older messages keep their time when a newer receipt replaces it, also after a restart', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final times = ReadTimes(client, prefs);
    Future<void> receipt(String event, String user, int ts) async {
      client.onSync.add(SyncUpdate(
          nextBatch: 'x',
          rooms: RoomsUpdate(join: {
            '!g:example.org': JoinedRoomUpdate(ephemeral: [
              BasicEvent(type: 'm.receipt', content: {
                event: {
                  'm.read': {user: {'ts': ts}}
                }
              })
            ])
          })));
      await pumpEventQueue();
    }

    await receipt(r'$a', anna, 1000);
    await receipt(r'$c', anna, 5000);
    await receipt(r'$c', me, 6000);
    await receipt(r'$c', bot, 6000);
    times.dispose();
    final again = ReadTimes.of[client] = ReadTimes(client, prefs);
    expect(again.inRoom('!g:example.org'), hasLength(2));
    final t = chat(group({anna: r'$c'}), [(r'$c', me), (r'$b', me), (r'$a', me)]);
    final r = ReadReceipts(t);
    DateTime at(int ms) => DateTime.fromMillisecondsSinceEpoch(ms);
    expect(r.readAt(t.events[2], anna), (time: at(1000), exact: true));
    expect(r.readAt(t.events[1], anna), (time: at(5000), exact: false));
    expect(r.readAt(t.events[0], anna), (time: at(5000), exact: true));
    await again.clear();
    expect(prefs.getKeys(), isEmpty);
    again.dispose();
    t.cancelSubscriptions();
  });

  testWidgets('Pictures under the message open the list of who has read it', (t) async {
    SharedPreferences.setMockInitialValues({});
    final timeline = chat(group({anna: r'$c'}), [(r'$c', me)]);
    addTearDown(timeline.cancelSubscriptions);
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: MessageBubble(
                event: timeline.events.single,
                timeline: timeline,
                receipts: ReadReceipts(timeline),
                theme: ThemeSettings(await SharedPreferences.getInstance()),
                first: true,
                showName: true,
                onReply: null,
                onOpen: () {},
                onReact: (_, _) {}))));
    await t.pump();
    await t.tap(find.byType(ReaderRow));
    await t.pumpAndSettle();
    expect(find.text('Read by 1'), findsOneWidget);
    expect(find.text('Anna'), findsOneWidget);
    expect(find.text('No read receipt yet (2)'), findsOneWidget);
    expect(find.text('Ben'), findsOneWidget);
    expect(find.text('Meta AI'), findsNothing);
  });

  test('Incognito: the network hears nothing unless asked to, for everything or one chat', () async {
    SharedPreferences.setMockInitialValues({});
    final account = AccountService(client, await SharedPreferences.getInstance());
    final r = group(const {});
    await r.readUpTo(EventId(r'$a'));
    await account.store.setIncognito(true).catchError((Object _) {});
    expect(r.incognito, isTrue);
    await r.readUpTo(EventId(r'$b'));
    await r.readUpTo(EventId(r'$b'), tell: true);
    await account.store.setIncognitoIn([r.id], false).catchError((Object _) {});
    expect(r.incognito, isFalse);
    await r.readUpTo(EventId(r'$c'));
    expect(r.marked, [(r'$a', true), (r'$b', false), (r'$b', true), (r'$c', true)]);
  });
}

class _Room extends Room {
  _Room(Client client, Map<String, String> receipts)
      : super(
            id: RoomId('!g:example.org'),
            client: client,
            summary: RoomSummary.fromJson({'m.joined_member_count': 6, 'm.invited_member_count': 0}),
            receiptState: LatestReceiptState(
                global: LatestReceiptStateForTimeline(ownPrivate: null, ownPublic: null, latestOwnReceipt: null, otherUsers: {
              for (final MapEntry(:key, :value) in receipts.entries) key: LatestReceiptStateData(EventId(value), 1798700000000),
            })));
  final marked = <(String, bool?)>[];
  @override
  Future<void> setReadMarker(EventId? eventId, {String? mRead, bool? public}) async => marked.add(('$eventId', public));
}

class _Database extends Fake implements DatabaseApi {
  @override
  int get maxFileSize => 1 << 20;
  @override
  Future<List<User>> getUsers(Room room) async => [];
}
