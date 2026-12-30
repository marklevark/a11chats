import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:matrix/matrix.dart';

import 'i18n.dart';
import 'link_draft.dart';
import 'networks.dart';
import 'place.dart';
import 'saved_files.dart';
import 'sticker.dart';

/// Unter dieser Adresse hebt das SDK eine Datei auf, bis sie verschickt ist.
Uri pendingFile(String txid) => Uri(scheme: 'cache', host: 'file', path: txid);

/// Hinweis, wenn etwas liegen blieb.
String get notAllSent => kIsWeb
    ? tr('Not everything was sent. Right-click or long press the failed message to send it again.')
    : tr('Not everything was sent. Long-press the failed message to send it again.');

/// Eine Nachricht auf dem Weg. [shown] ist fertig, sobald sie im Chat steht,
/// [sent] sagt danach, ob sie angekommen ist.
typedef Outgoing = ({Future<void> shown, Future<bool> sent});

/// Verschickt Dateien im Hintergrund, egal welche Seite gerade offen ist. Alle stehen
/// sofort im Chat. Je Chat geht eine nach der anderen raus, damit die Reihenfolge stimmt.
class Outbox {
  Outbox(this._client);
  final Client _client;

  /// Letzte Nachricht in der Schlange jedes Chats. Texte haben eine eigene, sie warten nicht auf große Dateien.
  final _last = <String, Future<bool>>{};

  /// Damit auch das Anzeigen in der richtigen Reihenfolge geschieht.
  Future<void> _showing = Future.value();

  /// Was noch unterwegs ist und wann es dazukam.
  final _waiting = <String, DateTime>{};
  int _open = 0, _round = 0;

  /// Solange noch etwas zu tun ist, darf Android die App nicht anhalten.
  bool get busy => _open > 0;

  /// Wann zuletzt etwas fertig wurde.
  DateTime? moved;

  /// Zählt Vorarbeit wie das Lesen der Dateien mit.
  Future<T> during<T>(Future<T> Function() work) async {
    _open++;
    try {
      return await work();
    } finally {
      _open--;
      moved = DateTime.now();
    }
  }

  /// Zeit zum Einsortieren. Was noch unterwegs ist, kommt nach allem, was schon da ist.
  DateTime order(Event e) =>
      _waiting[e.transactionId]?.add(const Duration(days: 3650)) ?? e.originServerTs;

  /// [thumbnail] ist das Standbild eines Videos. Für Bilder macht das SDK selbst eines.
  /// [origin] ist die Adresse der Datei auf dem Gerät, falls sie sich später dort öffnen lässt.
  Outgoing file(Room room, MatrixFile file,
      {Event? inReplyTo, Map<String, dynamic>? extraContent, MatrixImageFile? thumbnail, String? origin}) {
    final MatrixFile(:name, :mimeType, :msgType) = file;
    var info = file.info;
    Map<String, dynamic> content() =>
        {'msgtype': msgType, 'body': name, 'filename': name, 'info': info, ...?extraContent};
    // Beim erneuten Senden liest das SDK hier nach, was dazugehört.
    final extra = {
      if (inReplyTo != null) 'in_reply_to': inReplyTo.eventId,
      'extra_content': ?extraContent,
    };
    // In der Schlange bleibt nur die Ablage auf dem Gerät, sonst liegen viele Videos zugleich im Speicher.
    Uint8List? bytes = file.bytes;
    return _add(room, content, extra, prepare: (txid) async {
      if (origin != null) SavedFiles.of[_client]?.link(txid, origin);
      final data = bytes!;
      if (msgType == MessageTypes.Image && info['w'] == null) info = {...info, ...await imageSize(data)};
      await _client.database.storeFile(pendingFile(txid), data, DateTime.now().millisecondsSinceEpoch);
      bytes = null;
    }, send: (txid) async {
      final data = bytes ?? await _client.database.getFile(pendingFile(txid));
      if (data == null) throw StateError('File is gone');
      final id = await room.sendFileEvent(_restore(msgType, name, mimeType, info, data),
          txid: txid, inReplyTo: inReplyTo, extraContent: extraContent, thumbnail: thumbnail);
      if (id != null) SavedFiles.of[_client]?.sent(txid, id);
      return id;
    });
  }

  /// Wie [file], nur kommt das Bild als Sticker an. Netzwerke ohne Sticker bekommen ein Bild.
  Outgoing sticker(Room room, MatrixImageFile file, {Event? inReplyTo}) {
    if (!room.canSendType(EventTypes.Sticker)) return this.file(room, file, inReplyTo: inReplyTo);
    return _add(room, () => {'body': 'Sticker', 'info': file.info},
        {if (inReplyTo != null) 'in_reply_to': inReplyTo.eventId},
        type: EventTypes.Sticker,
        prepare: (txid) => _client.database.storeFile(pendingFile(txid), file.bytes, DateTime.now().millisecondsSinceEpoch),
        send: (txid) => _sendSticker(room, file, txid, inReplyTo));
  }

  Future<EventId?> _sendSticker(Room room, MatrixFile file, String txid, Event? inReplyTo) async {
    final content = await uploadPicture(_client, file, body: 'Sticker');
    final id = await sendStickerContent(room, content, txid: txid, inReplyTo: inReplyTo);
    if (id != null) await _client.database.deleteFile(pendingFile(txid));
    return id;
  }

  /// Sendet etwas Gescheitertes noch einmal. Das SDK allein machte aus einem Sticker eine leere Nachricht.
  Future<void> retry(Event e) async {
    if (e.type != EventTypes.Sticker) {
      final id = await e.sendAgain();
      if (id != null) SavedFiles.of[_client]?.sent(e.transactionId ?? e.eventId, id);
      return;
    }
    final txid = e.transactionId ?? e.eventId;
    if (e.hasAttachment) {
      await sendStickerContent(e.room, e.content, txid: txid);
      return;
    }
    final bytes = await _client.database.getFile(pendingFile(txid));
    if (bytes == null) throw StateError('File is gone');
    final quoted = e.unsigned?['in_reply_to'];
    await during(() async => _sendSticker(e.room, await asSticker(bytes), txid,
        quoted is String ? await e.room.getEventById(EventId(quoted)) : null));
  }

  Outgoing text(Room room, String text) => _add(room, () => {'msgtype': MessageTypes.Text, 'body': text}, const {},
      send: (txid) => room.sendTextEvent(text, txid: txid, parseCommands: false));

  Outgoing place(Room room, Point point, {Event? inReplyTo}) {
    final content = placeContent(point, tr('Location'));
    return _add(
        room,
        () => {
              ...content,
              if (inReplyTo != null) 'm.relates_to': {'m.in_reply_to': {'event_id': '${inReplyTo.eventId}'}},
            },
        {if (inReplyTo != null) 'in_reply_to': inReplyTo.eventId},
        send: (txid) => room.sendEvent({...content}, txid: txid, inReplyTo: inReplyTo));
  }

  /// Verschickt eine Textnachricht. Lädt die Vorschau zu [link] noch, steht der Text schon im Chat
  /// und geht raus, sobald sie da ist. Was man danach schreibt, überholt ihn nicht.
  Future<bool> message(Room room, Map<String, dynamic> content,
      {Event? inReplyTo, EventId? edit, Future<LinkDraft?>? link}) async {
    if (edit != null) {
      return during(() async =>
          await room.sendEvent(await withLink(_client, content, link), inReplyTo: inReplyTo, editEventId: edit) != null);
    }
    final lane = '${room.id} text';
    if (link == null && !_last.containsKey(lane)) return await room.sendEvent(content, inReplyTo: inReplyTo) != null;
    LinkDraft? ready;
    link?.then((d) => ready = d).ignore();
    return _add(
        room,
        () => {
              ...content,
              if (ready case final d?) previewKey: [d.content()],
              if (inReplyTo != null) 'm.relates_to': {'m.in_reply_to': {'event_id': '${inReplyTo.eventId}'}},
            },
        {if (inReplyTo != null) 'in_reply_to': inReplyTo.eventId},
        lane: lane,
        send: (txid) async =>
            room.sendEvent(await withLink(_client, content, link), txid: txid, inReplyTo: inReplyTo)).sent;
  }

  Outgoing _add(Room room, Map<String, dynamic> Function() content, Map<String, Object?> extra,
      {String type = EventTypes.Message,
      String? lane,
      Future<void> Function(String txid)? prepare,
      required Future<Object?> Function(String txid) send}) {
    final txid = _client.generateUniqueTransactionId(), round = _round, queue = lane ?? room.id, before = _last[queue];
    _waiting[txid] = DateTime.now();
    // Sonst hält das SDK die Nachricht nach einer Minute Warten für gescheitert.
    room.sendingQueueEventsByTxId.add(txid);

    Future<void> show() async {
      try {
        await prepare?.call(txid);
        if (round == _round) await _put(room, type, txid, content(), extra, EventStatus.sending);
      } catch (e, s) {
        // Verschickt wird sie trotzdem.
        Logs().w('Pending message could not be shown', e, s);
      }
    }

    final shown = _showing = _showing.then((_) => show());
    Future<bool> run() async {
      try {
        await before;
        await shown;
        return round == _round && await send(txid) != null;
      } catch (e, s) {
        Logs().e('Sending failed', e, s);
        if (round == _round) {
          await _put(room, type, txid, content(), extra, EventStatus.error)
              .catchError((Object e) => Logs().w('Failed message could not be marked', e));
        }
        return false;
      } finally {
        _waiting.remove(txid);
        room.sendingQueueEventsByTxId.remove(txid);
      }
    }

    final sent = during(run);
    _last[queue] = sent;
    sent.whenComplete(() {
      if (identical(_last[queue], sent)) _last.remove(queue);
    });
    return (shown: shown, sent: sent);
  }

  /// Zeigt eine Nachricht im Chat, die der Server noch nicht kennt. So macht es auch das SDK beim Senden.
  Future<void> _put(
          Room room, String type, String txid, Map<String, dynamic> content, Map<String, Object?> extra, EventStatus status) =>
      _client.database.transaction(() => _client.handleSync(SyncUpdate(
          nextBatch: '',
          rooms: RoomsUpdate(join: {
            room.id: JoinedRoomUpdate(
                timeline: TimelineUpdate(events: [
              MatrixEvent(
                  content: content,
                  type: type,
                  eventId: EventId(txid),
                  senderId: _client.userID!,
                  originServerTs: DateTime.now(),
                  unsigned: {messageSendingStatusKey: status.intValue, 'transaction_id': txid, ...extra})
            ]))
          }))));

  /// Beim Abmelden: Was noch wartet, geht nicht mehr raus.
  void clear() {
    _round++;
    _last.clear();
    _waiting.clear();
  }
}

/// Breite und Höhe, möglichst ohne das ganze Bild zu entpacken. Leer, wenn es sich nicht lesen lässt.
Future<Map<String, int>> imageSize(Uint8List bytes) async {
  try {
    if (kIsWeb) {
      // Der Browser nennt die Maße erst beim Entpacken.
      final codec = await ui.instantiateImageCodec(bytes);
      try {
        final image = (await codec.getNextFrame()).image;
        final size = {'w': image.width, 'h': image.height};
        image.dispose();
        return size;
      } finally {
        codec.dispose();
      }
    }
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    try {
      final image = await ui.ImageDescriptor.encoded(buffer);
      final size = {'w': image.width, 'h': image.height};
      image.dispose();
      return size;
    } finally {
      buffer.dispose();
    }
  } catch (_) {
    return const {};
  }
}

MatrixFile _restore(String type, String name, String mime, Map<String, dynamic> info, Uint8List bytes) {
  final w = info['w'] as int?, h = info['h'] as int?, duration = info['duration'] as int?;
  return switch (type) {
    MessageTypes.Image => MatrixImageFile(
        bytes: bytes, name: name, mimeType: mime, width: w, height: h, blurhash: info['xyz.amorgan.blurhash'] as String?),
    MessageTypes.Video =>
      MatrixVideoFile(bytes: bytes, name: name, mimeType: mime, width: w, height: h, duration: duration),
    MessageTypes.Audio => MatrixAudioFile(bytes: bytes, name: name, mimeType: mime, duration: duration),
    _ => MatrixFile(bytes: bytes, name: name, mimeType: mime),
  };
}
