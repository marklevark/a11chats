import 'package:intl/intl.dart';
import 'package:matrix/matrix.dart';
import 'call.dart';
import 'i18n.dart';
import 'place.dart';
import 'poll.dart';

String get _date => language == 'de' ? 'dd.MM.yyyy' : 'dd/MM/yyyy';

String clock(DateTime t) => DateFormat.Hm(language).format(t);

DateTime dayOf(DateTime t) => DateTime(t.year, t.month, t.day);

String dayLabel(DateTime t, [DateTime? now]) {
  final days = (dayOf(now ?? DateTime.now()).difference(dayOf(t)).inHours / 24).round();
  if (days == 0) return tr('Today');
  if (days == 1) return tr('Yesterday');
  if (days > 1 && days < 7) return DateFormat.EEEE(language).format(t);
  return DateFormat(_date, language).format(t);
}

/// Uhrzeit für heute, sonst der Tag.
String listTime(DateTime t, [DateTime? now]) => dayOf(t) == dayOf(now ?? DateTime.now()) ? clock(t) : dayLabel(t, now);

String fileSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
  return '${(bytes / 1024 / 1024).toStringAsFixed(1).replaceAll('.', language == 'de' ? ',' : '.')} MB';
}

/// Ersatztext, wenn die Bridge einen alten Anhang nicht mehr bekommen konnte.
String? lostMedia(Event e) {
  if (e.messageType != MessageTypes.Notice) return null;
  final kind = switch (_lost.firstMatch(e.text)) { final m? => (m[1] ?? m[2])?.toLowerCase(), _ => null };
  if (kind == null) return null;
  if (kind.contains('voice') || kind.contains('audio')) return tr('Voice message no longer available');
  if (kind.contains('photo') || kind.contains('image')) return tr('Photo no longer available');
  if (kind.contains('video') || kind.contains('gif')) return tr('Video no longer available');
  if (kind.contains('sticker')) return tr('Sticker no longer available');
  return tr('File no longer available');
}

final _lost = RegExp(r'^(?:Failed to bridge ([a-z ]+?)(?:,| after)|Old ([a-z ]+)\. )', caseSensitive: false);

/// Die Nachricht mit dem Text ihrer Bearbeitung, aber mit ihrer eigenen Zeit.
Event withEdit(Event message, Event edit) {
  final text = edit.content['m.new_content'];
  if (message.redacted ||
      edit.type != EventTypes.Message ||
      edit.relationshipEventId != message.eventId ||
      edit.senderId != message.senderId ||
      text is! Map) {
    return message;
  }
  return Event.fromJson({...message.toJson(), 'content': Map<String, Object?>.from(text)}, message.room);
}

String preview(Event e) {
  if (e.redacted) return tr('Message deleted');
  if (e.type == EventTypes.Encrypted) return tr('Decrypting message …');
  if (e.type == EventTypes.Sticker) return tr('Sticker');
  if (Poll.of(e) case final poll?) return tr('Poll: {0}', [poll.question]);
  if (e.type.contains('poll.start')) return tr('Poll');
  if (e.type != EventTypes.Message) return '';
  if (Call.of(e) case final call?) return call.label;
  return switch (e.messageType) {
    MessageTypes.Image => tr('Photo'),
    MessageTypes.Video => tr('Video'),
    MessageTypes.Audio => tr('Voice message'),
    MessageTypes.File => e.text.isEmpty ? tr('File') : e.text,
    MessageTypes.Location => Place.of(e)?.live ?? false ? tr('Live location') : tr('Location'),
    _ => lostMedia(e) ?? (e.text.isEmpty ? '' : e.plaintextBody),
  };
}

String duration(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

String futureDay(DateTime t, [DateTime? now]) {
  final days = (dayOf(t).difference(dayOf(now ?? DateTime.now())).inHours / 24).round();
  return switch (days) { 0 => tr('today'), 1 => tr('tomorrow'), _ => DateFormat('EEE, $_date', language).format(t) };
}

/// Eine Stelle nach dem Komma, aber nur, wenn sie nicht null ist.
String decimal(double v) =>
    v.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '').replaceAll('.', language == 'de' ? ',' : '.');
