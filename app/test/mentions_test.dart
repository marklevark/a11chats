import 'package:a11chats/core/mentions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matrix/matrix.dart';

void main() {
  late Client c;
  late Room r;
  const link = 'https://matrix.to/#/';

  Room group({Map<String, Object?>? features}) {
    final r = Room(
        id: RoomId('!g:example.org'), client: c, summary: RoomSummary.fromJson({'m.joined_member_count': 5}));
    void state(String type, String key, Map<String, Object?> content) =>
        // ignore: invalid_use_of_internal_member
        r.setState(StrippedStateEvent(type: type, content: content, senderId: UserId('@a:example.org'), stateKey: key));
    for (final (id, name) in [
      ('@whatsapp_1:example.org', 'Anna'),
      ('@whatsapp_2:example.org', 'Anna Lena'),
      ('@whatsapp_3:example.org', 'Jörg *Stern*'),
      ('@whatsapp_4:example.org', 'Anna'),
      ('@whatsappbot:example.org', 'WhatsApp bridge bot'),
      ('@me:example.org', 'Ich'),
    ]) {
      state('m.room.member', id, {'membership': 'join', 'displayname': name});
    }
    state('m.bridge', 'x', {'bridgebot': '@whatsappbot:example.org'});
    if (features != null) state('com.beeper.room_features', '', features);
    return r;
  }

  setUp(() {
    c = Client('test', database: _Database())..userID = UserId('@me:example.org');
    r = group();
  });

  test('Erwähnen geht nur in Gruppen, deren Netzwerk es kann', () {
    expect(canMention(r), isTrue);
    expect(canMention(group(features: {'formatting': {'user_link': 2}})), isTrue);
    expect(canMention(group(features: {'formatting': {'user_link': -1}})), isFalse);
    expect(canMention(group(features: {'reply': 2})), isFalse);
    expect(canMention(Room(id: RoomId('!d:example.org'), client: c)), isFalse);
  });

  test('Vorgeschlagen werden Mitglieder, aber weder die Bridge noch man selbst', () {
    final people = mentionable(r);
    expect([for (final u in people) u.calcDisplayname()], unorderedEquals(['Anna', 'Anna', 'Anna Lena', 'Jörg *Stern*']));
    expect(suggestMentions(people, 'jorg').single.id, '@whatsapp_3:example.org');
    expect(suggestMentions(people, 'lena').single.calcDisplayname(), 'Anna Lena');
    expect(suggestMentions(people, 'xyz'), isEmpty);
  });

  test('Ein @ mitten im Wort ist keine Erwähnung', () {
    expect(mentionAt('Hallo @an', 9), (start: 6, query: 'an'));
    expect(mentionAt('@', 1), (start: 0, query: ''));
    expect(mentionAt('mail@an', 7), isNull);
    expect(mentionAt('@ an', 4), isNull);
    expect(mentionAt('@a\nb', 4), isNull);
    expect(mentionAt('Hallo @an', 5), isNull);
  });

  test('Der längste Name gewinnt, und die gewählte Person bei gleichen Namen', () {
    final people = mentionable(r);
    expect(findMentions('@Anna Lena und @Annabel', people).single.user, '@whatsapp_2:example.org');
    expect(findMentions('(@Anna)', people, {'Anna': '@whatsapp_4:example.org'}).single.user, '@whatsapp_4:example.org');
  });

  test('Die Bridge bekommt Link und Kennung, im Text steht der Name', () {
    final m = textContent(r, 'Hallo @Anna Lena, **wichtig**');
    expect(m['body'], 'Hallo @Anna Lena, **wichtig**');
    expect(m['m.mentions'], {'user_ids': ['@whatsapp_2:example.org']});
    expect(m['formatted_body'],
        'Hallo <a href="$link@whatsapp_2:example.org">@Anna Lena</a>, <strong>wichtig</strong>');
    // Zeichen im Namen sind keine Formatierung.
    expect(textContent(r, '@Jörg *Stern*!')['formatted_body'],
        '<a href="$link@whatsapp_3:example.org">@Jörg *Stern*</a>!');
  });

  test('Ohne Besonderes bleibt es reiner Text', () {
    expect(textContent(r, 'Nur 2 < 3 & mehr'), {'msgtype': 'm.text', 'body': 'Nur 2 < 3 & mehr'});
    expect(textContent(r, 'Zeile 1\nZeile 2').containsKey('formatted_body'), isFalse);
  });

  test('Wer eine Antwort bekommt, gilt als erwähnt', () {
    Event message(String sender, Map<String, Object?> content) => Event(
        content: {'msgtype': 'm.text', 'body': 'x', ...content},
        type: EventTypes.Message,
        eventId: EventId('\$x'),
        senderId: UserId(sender),
        originServerTs: DateTime(2026),
        room: r);
    final m = textContent(r, 'Ja', inReplyTo: message('@whatsapp_1:example.org', {}));
    expect(m['m.mentions'], {'user_ids': ['@whatsapp_1:example.org']});
    expect(mentionsMe(message('@a:example.org', {'m.mentions': {'user_ids': ['@me:example.org']}})), isTrue);
    expect(mentionsMe(message('@a:example.org', {'m.mentions': {'room': true}})), isTrue);
    expect(mentionsMe(message('@a:example.org', {'m.mentions': {'user_ids': ['@b:example.org']}})), isFalse);
    expect(mentionsMe(message('@a:example.org', {})), isFalse);
  });
}

class _Database extends Fake implements DatabaseApi {}
