import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:matrix/matrix.dart';

import '../chats/media.dart' show captionOf;
import 'format.dart';
import 'i18n.dart';
import 'outbox.dart' show imageSize;
import 'sticker.dart' show uploadPicture;

/// Eine Nachricht, die der Server bis zu ihrem Termin zurückhält.
class Planned {
  const Planned(this.id, this.room, this.at, this.event);
  final String id;
  final Room? room;
  final DateTime at;

  /// Null, wenn sich die Nachricht auf diesem Gerät nicht lesen lässt.
  final Event? event;

  bool get isFile => event?.content['file'] != null || event?.content['url'] != null;

  /// Was sich ändern lässt: der Text oder die Bildunterschrift.
  String get text => switch (event) { null => '', final e when isFile => captionOf(e) ?? '', final e => e.text };

  /// So steht sie in Listen.
  String get label => switch (event) {
        null => tr('The text can\'t be read on this device.'),
        // Bei Dateien zählt der Name, bei Fotos und Videos genügt die Art.
        final e when isFile => [
            if (e.messageType == MessageTypes.File) e.content.tryGet<String>('filename') ?? tr('File') else preview(e),
            text,
          ].where((s) => s.isNotEmpty).join(': '),
        _ => text,
      };
}

/// Zeitversetzt senden. Die App verschlüsselt sofort, der Server hält die
/// Nachricht bis zum Termin zurück und kann sie nicht lesen.
extension Schedule on Client {
  Future<void> plan(Room room, Map<String, dynamic> content, DateTime at, {Event? inReplyTo}) async {
    final delay = at.difference(DateTime.now()).inMilliseconds;
    if (delay < 1000) throw ArgumentError(tr('The scheduled time is in the past.'));
    var type = EventTypes.Message;
    var data = {
      ...content,
      if (inReplyTo != null) 'm.relates_to': {'m.in_reply_to': {'event_id': inReplyTo.eventId.toString()}},
    };
    if (room.encrypted) {
      data = await encryption!.encryptGroupMessagePayload(RoomId(room.id), data);
      type = EventTypes.Encrypted;
    }
    await request(
        RequestType.PUT,
        '/client/v3/rooms/${Uri.encodeComponent(room.id)}/send/$type/${generateUniqueTransactionId()}',
        query: {'org.matrix.msc4140.delay': '$delay'},
        data: data);
  }

  /// Lädt die Datei verschlüsselt hoch und plant die Nachricht dazu.
  Future<void> planFile(Room room, MatrixFile file, DateTime at, {String caption = '', Event? inReplyTo}) async {
    final content = await uploadPicture(this, file, body: caption.isEmpty ? file.name : caption);
    final size = file.msgType == MessageTypes.Image ? await imageSize(file.bytes) : const <String, int>{};
    await plan(
        room,
        {
          ...content,
          'msgtype': file.msgType,
          'filename': file.name,
          'info': {...content['info'] as Map<String, dynamic>, ...size},
        },
        at,
        inReplyTo: inReplyTo);
  }

  Future<List<Planned>> planned() async {
    final out = <Planned>[];
    String? from;
    do {
      final page = await getScheduledDelayedEvents(from: from);
      for (final e in page.scheduledEvents) {
        final room = getRoomById(RoomId(e.roomId));
        Event? event;
        if (room != null) {
          event = Event(
              content: e.content,
              type: e.type,
              eventId: EventId('\$planned-${e.delayId}'),
              senderId: userID!,
              originServerTs: DateTime.fromMillisecondsSinceEpoch(e.runningSince),
              room: room);
          if (e.type == EventTypes.Encrypted) {
            event = await encryption!.decryptRoomEvent(event, waitForKeyBackupAndRetry: true);
            if (event.type == EventTypes.Encrypted) event = null;
          }
        }
        out.add(Planned(e.delayId, room, DateTime.fromMillisecondsSinceEpoch(e.runningSince + e.delay), event));
      }
      from = page.nextBatch;
    } while (from != null);
    return out..sort((a, b) => a.at.compareTo(b.at));
  }

  Future<void> cancelPlanned(Planned p) => manageDelayedEvent(p.id, DelayedEventAction.cancel);
  Future<void> sendPlannedNow(Planned p) => manageDelayedEvent(p.id, DelayedEventAction.send);

  /// Erst die neue Fassung anlegen, dann die alte entfernen: so geht nichts verloren.
  Future<void> replacePlanned(Planned p, {Map<String, dynamic>? content, DateTime? at}) async {
    final old = p.event!.content;
    await plan(p.room!, {...content ?? old, 'm.relates_to': ?old['m.relates_to']}, at ?? p.at);
    await cancelPlanned(p);
  }
}

/// Bekannter Stand der geplanten Nachrichten, damit Chats sie anzeigen können.
class PlannedList extends ChangeNotifier {
  PlannedList(this._client);
  final Client _client;
  List<Planned> all = const [];
  Timer? _timer;
  int _round = 0;

  List<Planned> of(Iterable<Room> rooms) {
    final ids = {for (final r in rooms) r.id};
    return [for (final p in all) if (p.room != null && ids.contains(p.room!.id)) p];
  }

  Future<void> refresh() async {
    final round = ++_round;
    final list = await _client.planned();
    if (round != _round) return;
    all = list;
    _timer?.cancel();
    // Ist die nächste hinausgegangen, verschwindet sie hier. Längere Wartezeiten kann der Browser nicht.
    final wait = list.firstOrNull?.at.difference(DateTime.now());
    if (wait != null && wait < const Duration(days: 20)) {
      // Geht die Uhr des Geräts vor, wäre sie hier längst fällig, obwohl der Server sie noch hat.
      _timer = Timer(wait.isNegative ? const Duration(seconds: 30) : wait + const Duration(seconds: 3), () => refresh().catchError((Object e) {
            Logs().w('Scheduled messages not available', e);
          }));
    }
    notifyListeners();
  }

  /// Beim Abmelden.
  void clear() {
    _round++;
    _timer?.cancel();
    all = const [];
  }
}
