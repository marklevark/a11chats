import 'package:matrix/matrix.dart';
import 'i18n.dart';

class Planned {
  const Planned(this.id, this.room, this.at, this.text);
  final String id;
  final Room? room;
  final DateTime at;
  final String text;
}

/// Zeitversetzt senden. Die App verschlüsselt sofort, der Server hält die
/// Nachricht bis zum Termin zurück und kann sie nicht lesen.
extension Schedule on Client {
  Future<void> plan(Room room, String text, DateTime at) async {
    final delay = at.difference(DateTime.now()).inMilliseconds;
    if (delay < 1000) throw ArgumentError(tr('The scheduled time is in the past.'));
    var type = EventTypes.Message;
    Map<String, dynamic> content = {'msgtype': MessageTypes.Text, 'body': text};
    if (room.encrypted) {
      content = await encryption!.encryptGroupMessagePayload(RoomId(room.id), content);
      type = EventTypes.Encrypted;
    }
    await request(
        RequestType.PUT,
        '/client/v3/rooms/${Uri.encodeComponent(room.id)}/send/$type/${generateUniqueTransactionId()}',
        query: {'org.matrix.msc4140.delay': '$delay'},
        data: content);
  }

  Future<List<Planned>> planned() async {
    final out = <Planned>[];
    String? from;
    do {
      final page = await getScheduledDelayedEvents(from: from);
      for (final e in page.scheduledEvents) {
        final room = getRoomById(RoomId(e.roomId));
        var body = e.content['body'] as String?;
        if (room != null && e.type == EventTypes.Encrypted) {
          final event = await encryption!.decryptRoomEvent(
              Event(
                  content: e.content,
                  type: e.type,
                  eventId: EventId('\$planned-${e.delayId}'),
                  senderId: userID!,
                  originServerTs: DateTime.fromMillisecondsSinceEpoch(e.runningSince),
                  room: room),
              waitForKeyBackupAndRetry: true);
          body = event.type == EventTypes.Encrypted ? null : event.body;
        }
        out.add(Planned(e.delayId, room, DateTime.fromMillisecondsSinceEpoch(e.runningSince + e.delay),
            body ?? tr('The text can\'t be read on this device.')));
      }
      from = page.nextBatch;
    } while (from != null);
    return out..sort((a, b) => a.at.compareTo(b.at));
  }

  Future<void> cancelPlanned(Planned p) => manageDelayedEvent(p.id, DelayedEventAction.cancel);
  Future<void> sendPlannedNow(Planned p) => manageDelayedEvent(p.id, DelayedEventAction.send);
}
