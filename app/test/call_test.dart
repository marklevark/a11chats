import 'package:a11chats/chats/forward_page.dart';
import 'package:a11chats/core/background.dart';
import 'package:a11chats/core/call.dart';
import 'package:a11chats/core/format.dart';
import 'package:a11chats/core/history.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matrix/matrix.dart' hide CallState;

/// Anrufe, so wie die Bridges sie in den Chat schreiben.
void main() {
  final client = Client('test', database: _NoDatabase())..userID = UserId('@me:example.org');
  final room = Room(id: RoomId('!a:example.org'), client: client);
  Event event(String type, String body, {String? call, bool own = false}) => Event(
      content: {
        'msgtype': 'm.$type',
        'body': body,
        if (call != null) Call.key: {'type': 'call', if (call.isNotEmpty) 'call_type': call},
      },
      type: EventTypes.Message,
      eventId: EventId('\$1'),
      senderId: UserId(own ? '@me:example.org' : '@telegram_1:example.org'),
      originServerTs: DateTime(2026, 12, 31),
      room: room);

  test('Jede Bridge schreibt Anrufe anders, zu lesen ist überall dasselbe', () {
    for (final (e, label, news) in [
      // WhatsApp
      (event('text', 'Incoming call. Use the WhatsApp app to answer.', call: ''), 'Incoming call', true),
      (event('text', 'Incoming video call. Use the WhatsApp app to answer.', call: 'video'), 'Incoming video call', true),
      // Signal
      (event('text', 'Incoming call', call: ''), 'Incoming call', true),
      (event('notice', 'Call ended'), 'Call ended', false),
      (event('text', 'Started a video call', call: 'video', own: true), 'Outgoing video call', false),
      // Telegram
      (event('notice', 'Started a call', call: 'voice'), 'Incoming call', true),
      (event('notice', 'Call missed'), 'Missed call', true),
      (event('notice', 'Video call missed', own: true), 'Video call not answered', false),
      (event('notice', 'Call rejected'), 'Call declined', false),
      (event('notice', 'Call ended (3 minutes and 5 seconds)'), 'Call ended · 3:05', false),
      (event('notice', 'Video call ended (1 hour, 2 minutes and 3 seconds)'), 'Video call ended · 1:02:03', false),
      // Messenger
      (event('text', 'Missed audio call', call: 'voice'), 'Missed call', true),
      (event('text', 'Audio call (0:42)', call: 'voice'), 'Call ended · 0:42', false),
      (event('text', 'Verpasster Anruf', call: 'voice'), 'Verpasster Anruf', true),
      // Discord
      (event('emote', '(anna started a call. Use the Discord app to answer.)'), 'Incoming call', true),
    ]) {
      expect((preview(e), Call.of(e)?.news), (label, news), reason: e.body);
      expect(canForward(e), isFalse, reason: e.body);
    }
  });

  test('Was jemand schreibt, wird nicht zum Anruf', () {
    for (final e in [
      event('text', 'Call missed'),
      event('text', 'Incoming call'),
      event('notice', 'Call ended the meeting early'),
      event('emote', 'started a call'),
    ]) {
      expect(Call.of(e), isNull, reason: e.body);
      expect(preview(e), e.body);
    }
  });

  test('Nur Hinweise anderer brauchen eine eigene Meldung', () {
    expect(Background.isQuietCall(event('notice', 'Call missed')), isTrue);
    expect(Background.isQuietCall(event('notice', 'Call missed', own: true)), isFalse);
    expect(Background.isQuietCall(event('notice', 'Unsupported message')), isFalse);
    expect(Background.isQuietCall(event('text', 'Incoming call', call: '')), isFalse, reason: 'meldet schon das SDK');
  });

  test('Im Suchindex bleibt ein Anruf ein Anruf', () {
    final log = RoomLog()..add(event('text', 'Incoming call. Use the WhatsApp app to answer.', call: ''));
    final kept = RoomLog.fromJson(log.toJson().cast<String, dynamic>());
    expect(preview(kept.list.single.event(room)), 'Incoming call');
  });
}

class _NoDatabase extends Fake implements DatabaseApi {}
