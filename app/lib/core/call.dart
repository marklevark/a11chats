import 'package:matrix/matrix.dart';

import 'i18n.dart';

/// Wie weit ein Anruf ist. [other] ist ein Text, den die App nicht kennt.
enum CallStage { ringing, missed, declined, ended, other }

/// Ein Anruf, den eine Bridge in den Chat geschrieben hat. Telefonieren kann nur die Original-App.
///
/// Was ankommt, hängt vom Netzwerk ab: WhatsApp meldet nur den Beginn, Signal Beginn und Ende,
/// Telegram auch das Ergebnis, Messenger nur das Ergebnis und Discord nur den Beginn.
class Call {
  const Call(this.state, {this.video = false, this.own = false, this.length = '', this.text = ''});
  final CallStage state;
  final bool video;

  /// Selbst angerufen, etwa am Handy.
  final bool own;

  /// Dauer wie „3:21“, leer ohne Angabe.
  final String length;
  final String text;

  /// So kennzeichnen die Bridges einen Anruf.
  static const key = 'com.beeper.action_message';

  static Call? of(Event e) {
    if (e.redacted || e.type != EventTypes.Message) return null;
    final body = e.text;
    final about = e.content.tryGetMap<String, Object?>(key);
    final state = about?['type'] == 'call'
        ? _state(body)
        : switch (e.messageType) {
            // Das Ergebnis schicken Signal und Telegram ohne Kennzeichen, Discord auch den Beginn.
            MessageTypes.Notice when _result.hasMatch(body) => _state(body),
            MessageTypes.Emote when _discord.hasMatch(body) => CallStage.ringing,
            _ => null,
          };
    if (state == null) return null;
    return Call(state,
        video: about?['call_type'] == 'video' || body.toLowerCase().contains('video'),
        own: e.senderId == e.room.client.userID,
        length: _length(body),
        text: body);
  }

  static CallStage _state(String body) {
    final s = body.toLowerCase();
    if (s.contains('missed')) return CallStage.missed;
    if (s.contains('rejected') || s.contains('declined')) return CallStage.declined;
    if (s.startsWith('incoming') || s.startsWith('started')) return CallStage.ringing;
    return _over.hasMatch(s) ? CallStage.ended : CallStage.other;
  }

  static final _result = RegExp(r'^(?:Video call|Call) (?:missed|disconnected|ended|rejected)(?: \([^)]*\))?$');
  static final _discord = RegExp(r'^\(.+ started a call\. Use the Discord app to answer\.\)$');
  static final _over = RegExp(r'^(?:audio call|video call|call|ended the video chat)\b');
  static final _clock = RegExp(r'\((\d+(?::\d\d){1,2})\)$');
  static final _words = RegExp(r'(\d+) (hour|minute|second)s?\b');

  /// Messenger schreibt „(3:21)“, Telegram „(3 minutes and 21 seconds)“.
  static String _length(String body) {
    if (_clock.firstMatch(body) case final m?) return m[1]!;
    var seconds = 0;
    for (final m in _words.allMatches(body)) {
      seconds += int.parse(m[1]!) * switch (m[2]) { 'hour' => 3600, 'minute' => 60, _ => 1 };
    }
    if (seconds == 0) return '';
    String two(int n) => n.toString().padLeft(2, '0');
    final h = seconds ~/ 3600, m = seconds ~/ 60 % 60, s = seconds % 60;
    return h > 0 ? '$h:${two(m)}:${two(s)}' : '$m:${two(s)}';
  }

  /// Angenommen oder abgelehnt. Dann hat man ihn schon bemerkt.
  bool get handled => state == CallStage.declined || state == CallStage.ended && length.isNotEmpty;

  /// Eine Meldung wert? Ein einfaches Ende sagt nicht, ob jemand abgenommen hat.
  bool get news => !own && !handled && state != CallStage.ended;

  String get label => switch (state) {
        CallStage.ringing when own => video ? tr('Outgoing video call') : tr('Outgoing call'),
        CallStage.ringing => video ? tr('Incoming video call') : tr('Incoming call'),
        CallStage.missed when own => video ? tr('Video call not answered') : tr('Call not answered'),
        CallStage.missed => video ? tr('Missed video call') : tr('Missed call'),
        CallStage.declined => video ? tr('Video call declined') : tr('Call declined'),
        CallStage.ended => '${video ? tr('Video call ended') : tr('Call ended')}${length.isEmpty ? '' : ' · $length'}',
        CallStage.other => text,
      };
}
