import 'dart:convert';
import 'dart:io';

import 'package:a11chats/api.dart';
import 'package:a11chats/chats/bubble.dart';
import 'package:a11chats/chats/chat_actions.dart';
import 'package:a11chats/chats/chat_page.dart';
import 'package:a11chats/chats/chats_page.dart';
import 'package:a11chats/chats/link_preview.dart';
import 'package:a11chats/chats/links.dart';
import 'package:a11chats/core/ai.dart';
import 'package:a11chats/core/background.dart';
import 'package:a11chats/core/contacts.dart';
import 'package:a11chats/core/format.dart';
import 'package:a11chats/core/fuzzy.dart';
import 'package:a11chats/core/i18n.dart';
import 'package:a11chats/core/networks.dart';
import 'package:a11chats/core/search.dart' show linkPattern;
import 'package:a11chats/l10n/de.dart';
import 'package:a11chats/core/store.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
// ignore: implementation_imports
import 'package:matrix/src/models/timeline_chunk.dart';
import 'package:matrix/matrix.dart' hide Contact;

void main() {
  setUpAll(() => initializeDateFormatting());

  test('Telefonnummern werden vereinheitlicht', () {
    expect(normalPhone('0049 170 / 000-0000'), '+491700000000');
    expect(normalPhone('+49 (170) 0000000'), '+491700000000');
    for (final bad in ['0170 0000000', '+49', 'Anna', '']) {
      expect(normalPhone(bad), isNull, reason: bad);
    }
    expect(phoneFromId('@whatsapp_491700000000:example.org'), '+491700000000');
    expect(phoneFromId('@whatsapp_lid-1234567890:example.org'), isNull);
  });

  test('Kontakt der Bridge wird gelesen', () {
    final c = Contact.fromJson('signal', {
      'id': 'abc',
      'name': '',
      'identifiers': ['tel:+491700000000', 'signal:anna.01'],
      'dm_room_mxid': '',
    });
    expect((c.name, c.phone, c.username, c.room), ('+491700000000', '+491700000000', 'anna.01', null));
  });

  test('Zusammengeführter Verlauf hat keine Lücken', () {
    DateTime at(int n) => DateTime.fromMillisecondsSinceEpoch(n);
    // Der erste Verlauf ist nur bis 50 geladen, Älteres aus dem zweiten wartet noch.
    expect(
        mergeTimelines([
          (events: [90, 70, 50], complete: false),
          (events: [80, 60, 40, 20], complete: true),
        ], at),
        [90, 80, 70, 60, 50]);
    expect(
        mergeTimelines([
          (events: [90, 50], complete: true),
          (events: [80, 20], complete: true),
        ], at),
        [90, 80, 50, 20]);
  });

  group('Älterer Verlauf', () {
    late Room room;
    setUp(() => room = Room(id: RoomId('!a:example.org'), client: Client('test', database: _NoDatabase())));
    List<Event> make(int from, int count, {bool edit = false}) => [
          for (var i = from; i < from + count; i++)
            Event(
                content: {
                  'msgtype': 'm.text',
                  'body': '$i',
                  if (edit) 'm.relates_to': {'rel_type': 'm.replace', 'event_id': '\$x'},
                },
                type: EventTypes.Message,
                eventId: EventId('\$$i'),
                senderId: UserId('@whatsapp_1:example.org'),
                originServerTs: DateTime(2026, 12, 27).subtract(Duration(minutes: i)),
                room: room),
        ];
    int visible(Timeline t) => t.events.where(isVisible).length;

    test('wird auch hinter vielen unsichtbaren Einträgen gefunden', () async {
      final t = _Server(room, make(0, 10, edit: true), [...make(10, 900, edit: true), ...make(910, 100)]);
      await loadOlder(() => [t], () => visible(t));
      expect(visible(t), greaterThanOrEqualTo(20));
      expect(t.requests, lessThan(10));
      t.cancelSubscriptions();
    });

    test('wird auch ohne gespeicherte Nachrichten geladen', () async {
      final t = _Server(room, [], make(0, 100));
      await loadOlder(() => [t], () => visible(t));
      expect(visible(t), 50);
      t.cancelSubscriptions();
    });

    test('endet, wenn nichts mehr kommt', () async {
      final t = _Server(room, [], []);
      await loadOlder(() => [t], () => visible(t));
      expect((visible(t), t.requests), (0, 1));
      t.cancelSubscriptions();
    });

    test('meldet einen Fehler weiter', () async {
      final t = _Server(room, [], make(0, 10), broken: true);
      await expectLater(loadOlder(() => [t], () => visible(t)), throwsException);
      t.cancelSubscriptions();
    });
  });

  test('Regeln prüfen Text und Netzwerk', () {
    const r = Rule(text: 'Rechnung', network: 'linkedin', action: 'label', label: 'Arbeit');
    expect(r.matches('Ihre rechnung ist da', 'linkedin'), isTrue);
    expect(r.matches('Ihre Rechnung ist da', 'signal'), isFalse);
    expect(r.matches('Hallo', 'linkedin'), isFalse);
    expect(const Rule(action: 'mute').matches('egal', null), isTrue);
    expect(Rule.fromJson(jsonDecode(jsonEncode(r.toJson())) as Map<String, dynamic>).label, 'Arbeit');
  });

  test('Tage werden verständlich benannt', () {
    final now = DateTime(2026, 3, 29, 1); // Nacht der Zeitumstellung
    expect(dayLabel(DateTime(2026, 3, 28, 23, 59), now), 'Yesterday');
    language = 'de';
    addTearDown(() => language = 'en');
    expect(futureDay(DateTime(2026, 3, 30, 0, 5), now), 'morgen');
    expect(dayLabel(DateTime(2026, 3, 28, 23, 59), now), 'Gestern');
  });

  test('Groq: Aufnahme ohne echten Dateinamen, verständliche Fehler', () async {
    final ai = Ai('schluessel', MockClient((r) async {
      expect(r.headers['Authorization'], 'Bearer schluessel');
      final body = latin1.decode(r.bodyBytes);
      expect(body, contains('filename="audio.ogg"'));
      expect(body, contains(Ai.speechModel));
      return http.Response(jsonEncode({'text': ' Hallo '}), 200);
    }));
    expect(await ai.transcribe(Uint8List(10), 'audio/ogg; codecs=opus'), 'Hallo');
    final bad = Ai('x', MockClient((_) async => http.Response('{}', 401)));
    expect(() => bad.summarize('Ich: Hallo'), throwsA(isA<ApiException>().having((e) => e.message, 'Text', contains('not valid'))));
  });

  test('Jeder Text der App ist übersetzt', () {
    final call = RegExp(r"\btr\(\s*'((?:[^'\\]|\\.)*)'");
    final hint = RegExp(r"'([A-Z][^']+\.)'");
    final used = <String>{};
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      if (f.path.contains('l10n')) continue;
      final source = f.readAsStringSync();
      for (final m in [...call.allMatches(source), if (f.path.endsWith('networks.dart')) ...hint.allMatches(source)]) {
        used.add(m[1]!.replaceAll(r"\'", "'").replaceAll(r'\n', '\n'));
      }
    }
    expect(used.length, greaterThan(150));
    expect(used.where((t) => !de.containsKey(t)), isEmpty);
    for (final MapEntry(:key, :value) in de.entries) {
      for (final i in ['{0}', '{1}']) {
        expect(value.contains(i), key.contains(i), reason: key);
      }
    }
  });

  test('Verlorene Medien und fehlende Bildtexte werden verständlich', () {
    final client = Client('test', database: _NoDatabase());
    Event event(Map<String, Object?> content) => Event(
        content: content,
        type: EventTypes.Message,
        eventId: EventId('\$1'),
        senderId: UserId('@whatsapp_1:example.org'),
        originServerTs: DateTime(2026),
        room: Room(id: RoomId('!a:example.org'), client: client));
    Event notice(String body) => event({'msgtype': 'm.notice', 'body': body});
    expect(preview(notice('Failed to bridge photo, please view it on the WhatsApp app')), 'Photo no longer available');
    expect(preview(notice('Failed to bridge voice message, please view it on the WhatsApp app')),
        'Voice message no longer available');
    expect(preview(notice('Old video. Media will be requested from your phone automatically soon.')),
        'Video no longer available');
    expect(preview(notice('Failed to bridge media after re-requesting it from your phone: x')), 'File no longer available');
    expect(lostMedia(event({'msgtype': 'm.text', 'body': 'Failed to bridge photo, haha'})), isNull);
    expect(preview(event({'msgtype': 'm.file', 'url': 'mxc://a/b'})), 'File');
  });

  test('Unscharfe Suche findet Tippfehler, aber keine fremden Wörter', () {
    int? score(String q, String text) => Fuzzy(q).score(text);
    expect(score('muller', 'Jörg Müller'), 0);
    expect(score('strasse', 'Straße 5'), 0);
    expect(score('Mülelr', 'Jörg Müller'), 1);
    expect(score('gebrutstag', 'Alles Gute zum Geburtstag!'), 1);
    expect(score('müller jörg', 'Jörg Müller'), 0);
    expect(score('hallo', 'Ballast'), isNull);
    expect(score('tom', 'Tim'), isNull, reason: 'kurze Wörter nur genau');
    expect(score('12345', 'Rechnung 12346'), isNull, reason: 'Zahlen nur genau');
    expect(score('', 'egal'), 0);
  });

  test('Häkchen: gelesen gilt auch für Älteres, beantwortet nur für Früheres', () {
    final client = Client('test', database: _NoDatabase())..userID = UserId('@me:example.org');
    LatestReceiptStateData at(String id) => LatestReceiptStateData(EventId(id), 0);
    final room = Room(
        id: RoomId('!a:example.org'),
        client: client,
        receiptState: LatestReceiptState(
            global: LatestReceiptStateForTimeline(
                ownPrivate: null,
                ownPublic: null,
                latestOwnReceipt: null,
                // Die eigene Bestätigung zählt nicht.
                otherUsers: {'@me:example.org': at('\$e'), '@whatsapp_1:example.org': at('\$b')})));
    var n = 0;
    Event event(String id, String sender) => Event(
        content: {'msgtype': 'm.text', 'body': id},
        type: EventTypes.Message,
        eventId: EventId(id),
        senderId: UserId(sender),
        originServerTs: DateTime(2026, 1, 1, 12, 0, 10 - n++),
        room: room);
    final events = [
      event('\$e', '@me:example.org'),
      event('\$d', '@whatsapp_1:example.org'),
      event('\$c', '@me:example.org'),
      event('\$b', '@me:example.org'),
      event('\$a', '@me:example.org'),
    ];
    final timeline = Timeline(room: room, chunk: TimelineChunk(events: events));
    final r = ReadReceipts(timeline);
    expect([for (final e in events) r.read(e)], [false, false, false, true, true]);
    expect([for (final e in events) r.answered(e)], [false, false, true, true, true]);
    timeline.cancelSubscriptions();
  });

  test('Verlorene Medien behalten ihre eigene Zeit', () {
    final room = Room(id: RoomId('!a:example.org'), client: Client('test', database: _NoDatabase()));
    Event event(String id, DateTime at, Map<String, Object?> content) => Event(
        content: content,
        type: EventTypes.Message,
        eventId: EventId(id),
        senderId: UserId('@whatsapp_1:example.org'),
        originServerTs: at,
        room: room);
    Event lost(String target) => event('\$edit', DateTime(2026, 12, 27), {
          'msgtype': 'm.notice',
          'body': '* Failed to bridge media after re-requesting it from your phone: x',
          'm.new_content': {'msgtype': 'm.notice', 'body': 'Failed to bridge media after re-requesting it from your phone: x'},
          'm.relates_to': {'rel_type': 'm.replace', 'event_id': target},
        });
    final photo = event('\$photo', DateTime(2022, 6, 18), {'msgtype': 'm.notice', 'body': 'Old photo. Media will be requested'});
    final fixed = withEdit(photo, lost('\$photo'));
    expect((fixed.eventId, fixed.originServerTs, fixed.relationshipType), (photo.eventId, photo.originServerTs, null));
    expect(preview(fixed), 'File no longer available');
    // Betrifft die Bearbeitung eine ältere Nachricht, bleibt die letzte unverändert.
    final text = event('\$text', DateTime(2023), {'msgtype': 'm.text', 'body': 'Hallo'});
    expect(withEdit(text, lost('\$photo')), same(text));
  });

  test('Mehrere Filter gelten zugleich', () {
    final client = Client('test', database: _NoDatabase());
    var n = 0;
    Room room(String name, String net, {List<String> tags = const [], int unread = 0}) {
      final r = Room(id: RoomId('!${n++}:example.org'), client: client, membership: Membership.join, notificationCount: unread);
      void state(String type, String key, Map<String, Object?> content) =>
          // ignore: invalid_use_of_internal_member
          r.setState(StrippedStateEvent(type: type, content: content, senderId: UserId('@a:example.org'), stateKey: key));
      state(EventTypes.RoomName, '', {'name': name});
      state('m.bridge', 'x', {'bridgebot': '@${net}bot:example.org'});
      r.roomAccountData['m.tag'] = BasicEvent(type: 'm.tag', content: {'tags': {for (final t in tags) t: <String, Object?>{}}});
      return r;
    }

    final rooms = [
      room('Anna', 'whatsapp', unread: 2, tags: ['u.Familie']),
      room('Bernd', 'signal', unread: 1),
      room('Clara', 'signal', tags: ['u.Familie']),
      room('Dora', 'linkedin', unread: 1),
      room('Emil', 'whatsapp', tags: ['m.lowpriority'], unread: 1),
      room('Müller', 'whatsapp'),
    ];
    List<String> names(Set<String> f, {String q = '', Set<String> snoozed = const {}}) =>
        [for (final r in filterRooms(rooms, filters: f, query: q, snoozed: snoozed)) r.title]..sort();
    // Emil ist archiviert.
    List<String> alone(String id) => [id];
    expect(Background.unreadChats(rooms, snoozed: const {}, personOf: alone), 3);
    expect(Background.unreadChats(rooms, snoozed: {rooms[3].id}, personOf: alone), 2);
    final person = [rooms[0].id, rooms[1].id];
    expect(Background.unreadChats(rooms, snoozed: const {}, personOf: (id) => person.contains(id) ? person : [id]), 2,
        reason: 'Zusammengefasste Chats zählen einmal');
    expect(names({}), ['Anna', 'Bernd', 'Clara', 'Dora', 'Müller']);
    expect(names({'net:whatsapp', 'net:signal'}), ['Anna', 'Bernd', 'Clara', 'Müller']);
    expect(names({'net:whatsapp', 'net:signal', 'unread'}), ['Anna', 'Bernd']);
    expect(names({'net:signal', 'label:Familie'}), ['Clara']);
    expect(names({'archive'}), ['Emil']);
    expect(names({'archive', 'net:signal'}), isEmpty);
    expect(names({}, snoozed: {rooms[0].id}), ['Bernd', 'Clara', 'Dora', 'Müller']);
    expect(names({'snoozed'}, snoozed: {rooms[0].id}), ['Anna']);
    expect(names({}, q: 'mulelr'), ['Müller']);
    expect(names({}, q: 'emil'), ['Emil'], reason: 'die Suche findet auch Archiviertes');
    expect(names({'net:signal'}, q: 'emil'), isEmpty);
  });

  test('Linkvorschau: nur mit Inhalt und nur für Webseiten', () {
    final room = Room(id: RoomId('!a:example.org'), client: Client('test', database: _NoDatabase()));
    LinkPreview? of(Object? list) => LinkPreview.of(Event(
        content: {'msgtype': 'm.text', 'body': 'x', 'com.beeper.linkpreviews': list},
        type: EventTypes.Message,
        eventId: EventId('\$1'),
        senderId: UserId('@a:example.org'),
        originServerTs: DateTime(2026),
        room: room));
    final p = of([
      {'matched_url': 'example.org/a', 'og:title': 'Titel', 'og:image:width': 400, 'og:image:height': '200', 'og:image': 'mxc://a/b'}
    ])!;
    expect(('${p.url}', p.title, p.ratio), ('https://example.org/a', 'Titel', 2.0));
    expect(of([{'matched_url': 'https://example.org'}]), isNull);
    expect(of([{'matched_url': 'intent://x', 'og:title': 'Titel'}]), isNull);
    expect(of('kaputt'), isNull);
  });

  test('Links enden vor Klammern, die nicht zu ihnen gehören', () {
    List<String> links(String s) => [for (final m in linkPattern.allMatches(s)) m[0]!];
    expect(links('[https://a.org/x/](https://a.org/x/?id=1)'), ['https://a.org/x/', 'https://a.org/x/?id=1']);
    expect(links('(siehe https://a.org/x)'), ['https://a.org/x']);
    expect(links('https://de.wikipedia.org/wiki/Bank_(Möbel) und https://a.org/?a[]=1'),
        ['https://de.wikipedia.org/wiki/Bank_(Möbel)', 'https://a.org/?a[]=1']);
  });

  test('Geteilte Beiträge: Link wird zum Knopf, der übrige Text bleibt', () {
    final room = Room(id: RoomId('!a:example.org'), client: Client('test', database: _NoDatabase()));
    (String, String, String)? of(String body, {bool image = true, String? external}) {
      final p = SharedPost.of(Event(
          content: {
            'msgtype': image ? 'm.image' : 'm.text',
            'body': body,
            if (image) ...{'filename': 'a.jpg', 'url': 'mxc://a/b'},
            'external_url': ?external,
          },
          type: EventTypes.Message,
          eventId: EventId('\$1'),
          senderId: UserId('@a:example.org'),
          originServerTs: DateTime(2026),
          room: room));
      return p == null ? null : ('${p.url}', p.label, p.rest);
    }

    const reel = 'https://www.instagram.com/reel/Abc/', full = '$reel?id=1_2&is_sponsored=false';
    expect(of('[$reel]($full)'), (full, 'View reel', ''));
    expect(of('[$reel]($full)', image: false), (full, 'View reel', ''));
    expect(of('Titel\n\n[$reel]($full)\n\nMehr'), (full, 'View reel', 'Titel\n\nMehr'));
    expect(of('[https://www.instagram.com/p/A/](https://www.instagram.com/p/A/?x=1)')!.$2, 'View post');
    expect(of('[https://www.instagram.com/stories/a/1](https://www.instagram.com/stories/a/1?x=1)')!.$2, 'View story');
    expect(of('[https://example.org/a](https://example.org/a?x=1)')!.$2, 'Open example.org');
    expect(of('Text\n\nhttps://www.facebook.com/reel/1', external: 'https://www.facebook.com/reel/1'),
        ('https://www.facebook.com/reel/1', 'View reel', 'Text'));

    expect(of('[$reel](https://example.org/reel/Abc/)'), isNull, reason: 'der Link führt woanders hin');
    expect(of('[https://example.org/a](https://example.org/a?x=1)', image: false), isNull);
    expect(of('Schau mal $reel', external: reel), isNull, reason: 'mitten im Satz bleibt der Link stehen');
    expect(of('Hallo', external: 'https://example.org/1'), isNull);
  });

  test('Zurückstellen: Vorschläge liegen immer in der Zukunft', () {
    for (var h = 0; h < 24 * 7; h++) {
      final now = DateTime(2026, 12, 21, h, 30);
      final all = snoozeChoices(now);
      expect(all.length, greaterThan(1));
      for (final (label, at) in all) {
        expect(at.isAfter(now), isTrue, reason: '$label $now');
      }
      expect({for (final c in all) c.$2}.length, all.length, reason: 'keine doppelten Zeiten: $now');
    }
  });

  test('Bester Name: Nummern und Platzhalter zählen nicht', () {
    expect(bestName(['+49 170 0000000', 'Anna']), 'Anna');
    expect(bestName(['+491700000000', '']), isNull);
    expect(bestName(['+49∙∙∙∙∙∙∙00', '+49 (170) 000-0000', 'Unbekannt']), isNull);
    expect(bestName(['+491700000000', '🌸']), '🌸');
  });

  test('Telefonbuch bekommt die Namen aus WhatsApp', () {
    const phone = '+491700000000';
    final rows = addressBook(const [
      Contact(network: 'gmessages', id: '1', name: phone, phone: phone, room: '!sms'),
      Contact(network: 'signal', id: '2', name: 'A. Signal', phone: phone, room: '!signal'),
      Contact(network: 'instagram', id: '3', name: 'Ben', room: '!insta'),
      Contact(network: 'whatsapp', id: '4', name: 'Anna', phone: phone, room: '!wa'),
      Contact(network: 'whatsapp', id: '5', name: '+491700000001', phone: '+491700000001', room: '!neu'),
    ], (r) => [r]);
    expect({for (final r in rows) r['room']: r['name']},
        {'!wa': 'Anna', '!neu': '+491700000001', '!sms': 'Anna', '!signal': 'Anna', '!insta': 'Ben'});
  });

  test('Kennt WhatsApp keinen Namen, zählt der aus einem anderen Netzwerk', () {
    const phone = '+491700000000';
    final rows = addressBook(const [
      Contact(network: 'whatsapp', id: '1', name: phone, phone: phone, room: '!wa'),
      Contact(network: 'signal', id: '2', name: 'Anna', phone: phone, room: '!signal'),
    ], (r) => [r]);
    expect([for (final r in rows) r['name']], ['Anna', 'Anna']);
  });

  test('Zusammengefasste Chats werden im Telefonbuch eine Person', () {
    const merged = ['!insta', '!wa'];
    final rows = addressBook(const [
      Contact(network: 'instagram', id: '1', name: 'anna.insta', room: '!insta'),
      Contact(network: 'signal', id: '2', name: 'A. Signal', phone: '+491700000000', room: '!signal'),
      Contact(network: 'whatsapp', id: '3', name: 'Anna', phone: '+491700000000', room: '!wa'),
      Contact(network: 'telegram', id: '4', name: 'Ben', room: '!ben'),
      Contact(network: 'instagram', id: '5', name: 'Ben', room: '!ben2'),
    ], (r) => merged.contains(r) ? merged : [r]);
    final person = {for (final r in rows) r['room']: r['person']};
    expect({person['!insta'], person['!signal'], person['!wa']}, hasLength(1));
    expect({...person.values}, hasLength(3), reason: 'gleicher Name allein verbindet niemanden');
    expect({for (final r in rows) if (r['person'] == person['!wa']) r['name']}, {'Anna'});
  });

  test('Zusammengefasste Chats behalten im Telefonbuch jede Nummer', () {
    const merged = ['!a', '!weg', '!b'];
    final rows = addressBook(const [
      Contact(network: 'whatsapp', id: '1', name: 'Anna', phone: '+491700000000', room: '!a'),
      Contact(network: 'signal', id: '2', name: 'Anna Arbeit', phone: '+491700000001', room: '!b'),
    ], (r) => merged.contains(r) ? merged : [r]);
    expect({for (final r in rows) r['person']}, hasLength(1));
    expect([for (final r in rows) r['phone']], ['+491700000000', '+491700000001']);
  });

  group('Vorschläge zum Zusammenfassen', () {
    const phone = '+491700000000';
    const wa = Contact(network: 'whatsapp', id: '1', name: 'Anna Keller', phone: phone, room: '!wa');
    const signal = Contact(network: 'signal', id: '2', name: 'Anni', phone: phone, room: '!signal');
    const insta = Contact(network: 'instagram', id: '3', name: 'keller, ANNA 🌸', room: '!insta');
    List<(bool, List<List<String?>>)> find(List<Contact> all,
            {List<String> merged = const [], List<List<String>> notSame = const []}) =>
        [
          for (final s in suggestMerges(all, (r) => merged.contains(r) ? merged : [r], notSame))
            (s.phone, [for (final p in s.people) [for (final c in p) c.room]])
        ];

    test('Gleiche Nummer geht vor, danach zählt der volle Name', () {
      expect(find([insta, wa, signal]).toString(), '[(true, [[!wa], [!signal]])]');
      expect(find([insta, wa, signal], merged: ['!wa', '!signal']).toString(), '[(false, [[!insta], [!wa, !signal]])]');
      expect(find([insta, wa, signal], merged: ['!wa', '!signal', '!insta']), isEmpty);
    });

    test('Ein Vorname, eine Nummer als Name und Dienste reichen nicht', () {
      expect(
          find(const [
            Contact(network: 'instagram', id: '1', name: 'Anna', room: '!a'),
            Contact(network: 'linkedin', id: '2', name: 'Anna', room: '!b'),
            Contact(network: 'whatsapp', id: '3', name: '+49 170 1', room: '!c'),
            Contact(network: 'signal', id: '4', name: '+49 170 1', room: '!d'),
            Contact(network: 'telegram', id: '5', name: 'Wetter Bot', username: 'wetterbot', room: '!e'),
            Contact(network: 'discord', id: '6', name: 'Wetter Bot', room: '!f'),
          ]),
          isEmpty);
    });

    test('Abgelehntes kommt erst wieder, wenn ein weiterer Chat dazukommt', () {
      const refused = [['!signal', '!wa']];
      expect(find([wa, signal], notSame: refused), isEmpty);
      const sms = Contact(network: 'gmessages', id: '4', name: phone, phone: phone, room: '!sms');
      expect(find([wa, signal, sms], notSame: refused).single.$2, hasLength(3));
      // Die Nummer ist abgelehnt, der gleiche Name mit einem anderen Chat zählt trotzdem.
      expect(find([wa, signal, insta], notSame: refused).toString(), '[(false, [[!wa], [!insta]])]');
    });
  });
}

class _NoDatabase implements DatabaseApi {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

/// Verlauf, dessen älterer Teil erst auf Anfrage kommt.
class _Server extends Timeline {
  _Server(Room room, List<Event> known, this.older, {this.broken = false})
      : super(room: room, chunk: TimelineChunk(events: known));
  final List<Event> older;
  final bool broken;
  int requests = 0;

  @override
  bool get canRequestHistory => events.isEmpty || older.isNotEmpty;

  @override
  Future<void> requestHistory({int historyCount = 30, StateFilter? filter}) async {
    requests++;
    if (broken) throw Exception('offline');
    final page = older.take(historyCount).toList();
    older.removeRange(0, page.length);
    events.addAll(page);
  }
}
