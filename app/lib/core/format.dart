import 'package:intl/intl.dart';
import 'package:matrix/matrix.dart';

String clock(DateTime t) => DateFormat.Hm('de').format(t);

DateTime dayOf(DateTime t) => DateTime(t.year, t.month, t.day);

String dayLabel(DateTime t, [DateTime? now]) {
  final days = (dayOf(now ?? DateTime.now()).difference(dayOf(t)).inHours / 24).round();
  if (days == 0) return 'Heute';
  if (days == 1) return 'Gestern';
  if (days > 1 && days < 7) return DateFormat.EEEE('de').format(t);
  return DateFormat('dd.MM.yyyy', 'de').format(t);
}

/// Uhrzeit für heute, sonst der Tag.
String listTime(DateTime t, [DateTime? now]) => dayLabel(t, now) == 'Heute' ? clock(t) : dayLabel(t, now);

String fileSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
  return '${(bytes / 1024 / 1024).toStringAsFixed(1).replaceAll('.', ',')} MB';
}

String preview(Event e) {
  if (e.redacted) return 'Nachricht gelöscht';
  if (e.type == EventTypes.Encrypted) return 'Nachricht wird entschlüsselt …';
  if (e.type == EventTypes.Sticker) return 'Sticker';
  if (e.type.contains('poll.start')) return 'Umfrage';
  if (e.type != EventTypes.Message) return '';
  return switch (e.messageType) {
    MessageTypes.Image => 'Foto',
    MessageTypes.Video => 'Video',
    MessageTypes.Audio => 'Sprachnachricht',
    MessageTypes.File => e.body.isEmpty ? 'Datei' : e.body,
    MessageTypes.Location => 'Standort',
    _ => e.plaintextBody,
  };
}

String duration(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

String futureDay(DateTime t, [DateTime? now]) {
  final days = (dayOf(t).difference(dayOf(now ?? DateTime.now())).inHours / 24).round();
  return switch (days) { 0 => 'heute', 1 => 'morgen', _ => DateFormat('EEE, dd.MM.yyyy', 'de').format(t) };
}
