import 'dart:convert';
import 'dart:io';

import 'package:a11chats/api.dart';
import 'package:a11chats/chats/chat_page.dart';
import 'package:a11chats/core/ai.dart';
import 'package:a11chats/core/contacts.dart';
import 'package:a11chats/core/format.dart';
import 'package:a11chats/core/i18n.dart';
import 'package:a11chats/l10n/de.dart';
import 'package:a11chats/core/store.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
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
}

class _NoDatabase implements DatabaseApi {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}
