import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:matrix/matrix.dart' hide Device;
import 'package:vodozemac/vodozemac.dart' show CryptoUtils;

import 'call.dart';
import 'fuzzy.dart';
import 'history_files.dart' if (dart.library.js_interop) 'history_files_web.dart' as platform;
import 'networks.dart';
import 'search.dart';

/// Wo der Suchindex liegt. Alle Inhalte sind schon verschlüsselt.
abstract class HistoryFiles {
  Future<Uint8List?> read(String name);
  Future<void> write(String name, Uint8List bytes);
  Future<void> delete(String name);
  Future<List<String>> names();
}

/// Eine Nachricht im Suchindex.
class Entry {
  Entry(this.id, this.at, this.sender, this.kind, this.type, this.text, this.content);
  Entry.fromJson(List<dynamic> j)
      : this(j[0] as String, j[1] as int, j[2] as String, Kind.values[j[3] as int], j[4] as String, j[5] as String,
            j.length > 6 ? (j[6] as Map).cast<String, Object?>() : null);
  List<Object?> toJson() => [id, at, sender, kind.index, type, text, ?content];

  final String id, sender, type;
  final int at;
  Kind kind;
  String text;

  /// Nur bei Dateien, Umfragen und Anrufen, um sie ohne den Server anzuzeigen.
  final Map<String, Object?>? content;
  bool removed = false;
  String? _folded;

  /// Der Text so, wie [Fuzzy] ihn vergleicht.
  String get folded => _folded ??= fold(text);

  void edit(String now) {
    text = now;
    _folded = null;
    if (content == null) kind = linkPattern.hasMatch(now) ? Kind.links : Kind.any;
  }

  Event event(Room room) => Event(
      content: {...?content, 'msgtype': type, 'body': text},
      type: EventTypes.Message,
      eventId: EventId(id),
      senderId: UserId(sender),
      originServerTs: DateTime.fromMillisecondsSinceEpoch(at),
      room: room);
}

/// Der Suchindex eines Chats. [list] wächst nur, damit eine laufende Suche ihre Stelle behält.
class RoomLog {
  RoomLog();
  RoomLog.fromJson(Map<String, dynamic> j)
      : head = j['head'] as String?,
        from = j['from'] as String?,
        complete = j['complete'] as bool,
        locked = {...(j['locked'] as List).cast<String>()} {
    (j['edits'] as Map).forEach((k, v) => edits[k as String] = (at: (v as List)[0] as int, by: v[1] as String, text: v[2] as String));
    for (final e in j['list'] as List) {
      _put(Entry.fromJson(e as List));
    }
    // Frühere Versionen behielten die Bearbeitungen gelöschter Nachrichten. Ist der Verlauf
    // vollständig, kommt zu diesen keine Nachricht mehr.
    if (complete) {
      final before = edits.length;
      edits.removeWhere((id, _) => !_byId.containsKey(id) && !locked.contains(id));
      changed = edits.length != before;
    }
  }
  Map<String, Object?> toJson() => {
        'head': head,
        'from': from,
        'complete': complete,
        'locked': [...locked],
        'edits': {for (final MapEntry(:key, value: v) in edits.entries) key: [v.at, v.by, v.text]},
        'list': [for (final e in list) if (!e.removed) e.toJson()],
      };

  final list = <Entry>[];
  final _byId = <String, Entry>{};

  /// Neueste bekannte Nachricht, ab da fehlt etwas.
  String? head;

  /// Ab hier geht es auf dem Server mit Älterem weiter.
  String? from;
  bool complete = false;

  /// Noch nicht entschlüsselte Nachrichten, der Schlüssel kommt manchmal erst später.
  Set<String> locked = {};

  /// Die neueste Bearbeitung je Nachricht. Rückwärts gelesen kommt sie vor der Nachricht selbst.
  final edits = <String, ({int at, String by, String text})>{};
  bool changed = false;

  static const _longest = 4000;
  static String _short(String s) => s.length > _longest ? s.substring(0, _longest) : s;

  bool knows(String id) => id == head || _byId.containsKey(id) || locked.contains(id);

  void _put(Entry e) {
    _byId[e.id] = e;
    list.add(e);
  }

  void _remove(String id) {
    locked.remove(id);
    edits.remove(id);
    final e = _byId.remove(id);
    if (e == null) return;
    e
      ..removed = true
      ..edit('');
  }

  void add(Event e) {
    final id = e.eventId.toString();
    changed = true;
    if (e.type == EventTypes.Redaction) {
      if (e.redacts case final r?) _remove(r.toString());
      return;
    }
    if (e.redacted) return _remove(id);
    if (e.type == EventTypes.Encrypted) {
      if (locked.length < 2000) locked.add(id);
      return;
    }
    locked.remove(id);
    if (e.type != EventTypes.Message) return;
    if (e.relationshipType == RelationshipTypes.edit) {
      final target = e.relationshipEventId?.toString();
      final now = switch (e.content['m.new_content']) { {'body': final String s} => _short(s), _ => null };
      if (target == null || now == null) return;
      final at = e.originServerTs.millisecondsSinceEpoch;
      if (edits[target] case final old? when old.at > at) return;
      edits[target] = (at: at, by: e.senderId.toString(), text: now);
      _edited(target);
      return;
    }
    if (_byId.containsKey(id)) return;
    final whole = e.hasAttachment || e.content.containsKey(PollEventContent.startType) || Call.of(e) != null;
    _put(Entry(
        id,
        e.originServerTs.millisecondsSinceEpoch,
        e.senderId.toString(),
        Kind.values.skip(1).firstWhere((k) => isKind(e, k), orElse: () => Kind.any),
        e.messageType,
        _short(e.text),
        whole ? ({...e.content}..removeWhere((k, _) => const {'body', 'msgtype', 'formatted_body', 'm.relates_to'}.contains(k))) : null));
    _edited(id);
  }

  void _edited(String id) {
    final e = _byId[id], now = edits[id];
    if (e != null && now != null && e.sender == now.by && e.text != now.text) e.edit(now.text);
  }
}

RoomLog _parse(Uint8List plain) => RoomLog.fromJson(jsonDecode(utf8.decode(plain)) as Map<String, dynamic>);

/// Alte Nachrichten zum Durchsuchen. Der Server kennt nur Verschlüsseltes, deshalb merkt sich
/// die App den Text auf dem Gerät, verschlüsselt mit einem Schlüssel aus dem Passwort.
class History {
  History(this.client, this._key, {HistoryFiles? files}) : _files = files ?? platform.openHistoryFiles();
  final Client client;
  final Uint8List? Function() _key;
  final HistoryFiles _files;

  final _logs = <String, Future<RoomLog>>{};
  final _last = <String, Future<void>>{};

  /// Chats, in denen seit dem letzten Nachholen nichts passiert ist.
  final _fresh = <String>{};
  final _retried = <String>{};

  /// Chats, deren Verlauf vollständig eingelesen ist.
  final _whole = <String>{};
  StreamSubscription<SyncUpdate>? _sub;
  Timer? _forget;
  int _round = 0;
  int _users = 0;
  bool _building = false;

  static const _page = 500, _farthest = 5000;

  /// Nacheinander je Chat, sonst liest zweimal dieselbe Seite.
  Future<T> _turn<T>(Room room, Future<T> Function() work) {
    final next = (_last[room.id] ?? Future<void>.value()).then((_) => work());
    _last[room.id] = next.then<void>((_) {}, onError: (Object _) {});
    return next;
  }

  /// Hält den Index im Speicher, solange gesucht wird, und noch etwas danach.
  void hold() {
    _users++;
    _forget?.cancel();
  }

  void release() {
    if (--_users > 0) return;
    _forget?.cancel();
    _forget = Timer(const Duration(minutes: 3), _logs.clear);
  }

  Future<RoomLog> open(Room room) => _logs[room.id] ??= _read(room);

  Future<RoomLog> _read(Room room) async {
    final key = _key();
    if (key == null) return RoomLog();
    try {
      final sealed = await _files.read(_name(key, room.id));
      if (sealed != null) {
        final plain = _openSealed(key, sealed);
        // Große Verläufe zu lesen dauert länger als ein Bild, dafür gibt es einen eigenen Isolate.
        return plain.length < 200000 ? _parse(plain) : await compute(_parse, plain);
      }
    } catch (e) {
      // Dann entsteht er neu.
      Logs().w('Search index not readable', e);
    }
    return RoomLog();
  }

  Future<void> _save(Room room, RoomLog log) async {
    final key = _key(), round = _round;
    if (!log.changed || key == null) return;
    log.changed = false;
    try {
      final bytes = _seal(key, utf8.encode(jsonEncode(log.toJson())));
      if (round == _round) await _files.write(_name(key, room.id), bytes);
      // Währenddessen abgemeldet: nichts darf liegen bleiben.
      if (round != _round) await _files.delete(_name(key, room.id));
    } catch (e) {
      log.changed = true;
      Logs().w('Search index not saved', e);
    }
  }

  static Uint8List _part(Uint8List key, String purpose) => CryptoUtils.hmac(key: key, input: utf8.encode(purpose));

  static String _name(Uint8List key, String room) =>
      [for (final b in _part(key, 'room/$room')) b.toRadixString(16).padLeft(2, '0')].join();

  static Uint8List _seal(Uint8List key, List<int> plain) {
    final random = Random.secure();
    final iv = Uint8List.fromList([for (var i = 0; i < 16; i++) i < 8 ? random.nextInt(256) : 0]);
    final body = CryptoUtils.aesCtr(input: plain, key: _part(key, 'encrypt'), iv: iv);
    final all = Uint8List(16 + body.length + 32)
      ..setAll(0, iv)
      ..setAll(16, body);
    return all..setAll(16 + body.length, CryptoUtils.hmac(key: _part(key, 'check'), input: Uint8List.sublistView(all, 0, 16 + body.length)));
  }

  static Uint8List _openSealed(Uint8List key, Uint8List all) {
    if (all.length < 48) throw const FormatException('too short');
    final end = all.length - 32;
    final mac = CryptoUtils.hmac(key: _part(key, 'check'), input: Uint8List.sublistView(all, 0, end));
    var wrong = 0;
    for (var i = 0; i < 32; i++) {
      wrong |= mac[i] ^ all[end + i];
    }
    if (wrong != 0) throw const FormatException('changed');
    return CryptoUtils.aesCtr(
        input: Uint8List.sublistView(all, 16, end), key: _part(key, 'encrypt'), iv: Uint8List.sublistView(all, 0, 16));
  }

  Future<Event> _decrypt(Event e, {bool store = false}) async => e.type != EventTypes.Encrypted
      ? e
      : await client.encryption?.decryptRoomEvent(e,
              waitForKeyBackupAndRetry: true, store: store, updateType: EventUpdateType.history) ??
          e;

  Future<({List<Event> events, String? next})> _server(Room room, String from) async {
    final r = await client.getRoomEvents(RoomId(room.id), Direction.b,
        from: from,
        limit: _page,
        filter: jsonEncode(
            StateFilter(types: const [EventTypes.Message, EventTypes.Encrypted, EventTypes.Redaction]).toJson()));
    return (
      events: [for (final m in r.chunk) await _decrypt(Event.fromMatrixEvent(m, room))],
      next: r.chunk.isEmpty && r.end == from ? null : r.end
    );
  }

  /// Nimmt alles auf, was seit dem letzten Mal dazukam.
  Future<void> catchUp(Room room) {
    _sub ??= client.onSync.stream.listen((s) => _fresh.removeAll({...?s.rooms?.join?.keys.map((k) => k.toString())}));
    return _turn(room, () async {
      final round = _round;
      if (_fresh.contains(room.id)) return;
      final log = await open(room);
      _fresh.add(room.id);
      try {
        await _catchUp(room, log);
        if (_retried.add(room.id)) await _unlock(room, log);
      } catch (_) {
        _fresh.remove(room.id);
        rethrow;
      } finally {
        if (round == _round) await _save(room, log);
      }
    });
  }

  Future<void> _catchUp(Room room, RoomLog log) async {
    const count = 200;
    final events = <Event>[];
    var met = false;
    String? token;
    // Kommt währenddessen eine Lücke dazu, passen Liste und Stelle nicht zusammen.
    do {
      token = room.prev_batch;
      events.clear();
      for (var start = 0; !met; start += count) {
        final part = await client.database.getEventList(room, start: start, limit: count);
        for (final e in part) {
          if (!e.status.isSent) continue;
          met = log.head != null && log.head == e.eventId.toString();
          if (met) break;
          events.add(await _decrypt(e, store: true));
        }
        if (part.length < count) break;
      }
    } while (token != room.prev_batch && !met);

    if (met && events.isEmpty) return;
    final first = log.head == null;
    var next = token;
    while (!met && !first && next != null && events.length < _farthest) {
      final part = await _server(room, next);
      for (final e in part.events) {
        met = log.knows(e.eventId.toString());
        if (met) break;
        events.add(e);
      }
      next = part.next;
    }
    // Älteste zuerst, damit Löschungen und Bearbeitungen ihre Nachricht schon vorfinden.
    events.reversed.forEach(log.add);
    if (events.isNotEmpty) log.head = events.first.eventId.toString();
    // Zu viel dazwischen: der Rest kommt beim Lesen der älteren Nachrichten.
    if (!met) {
      log
        ..from = next
        ..complete = next == null
        ..changed = true;
    }
  }

  Future<void> _unlock(Room room, RoomLog log) async {
    for (final id in log.locked.take(100).toList()) {
      final e = await room.getEventById(EventId(id));
      if (e == null) {
        log.locked.remove(id);
      } else {
        final open = await _decrypt(e);
        if (open.type != EventTypes.Encrypted) log.add(open);
      }
    }
  }

  /// Holt die nächste Seite älterer Nachrichten. Falsch, wenn es keine mehr gibt.
  Future<bool> extend(Room room, {bool save = true}) => _turn(room, () async {
        final log = await open(room);
        final from = log.from, round = _round;
        if (log.complete || from == null) return false;
        final part = await _server(room, from);
        part.events.forEach(log.add);
        log
          ..from = part.next
          ..complete = part.next == null
          ..changed = true;
        if (round == _round && (save || log.complete)) await _save(room, log);
        return !log.complete;
      });

  /// Liest nach und nach alle Chats ein, solange [go] es erlaubt. Danach findet die Suche alles sofort.
  Future<void> build(Future<bool> Function() go, {Duration pause = const Duration(milliseconds: 400)}) async {
    if (_building || _key() == null) return;
    _building = true;
    final round = _round;
    Future<bool> on() async => round == _round && await go() && round == _round;
    try {
      await client.roomsLoading;
      final rooms = [for (final r in client.rooms) if (r.membership == Membership.join && !r.isBridgeControl) r]
        ..sort((a, b) => b.latestEventReceivedTime.compareTo(a.latestEventReceivedTime));
      for (final room in rooms) {
        if (!await on()) return;
        if (_fresh.contains(room.id) && _whole.contains(room.id)) continue;
        final held = _logs.containsKey(room.id);
        try {
          await catchUp(room);
          try {
            // Gespeichert wird immer der ganze Verlauf, deshalb seltener, je länger er schon ist.
            var next = 5;
            for (var page = 1; await on(); page++) {
              final save = page == next;
              if (save) next += max(5, page ~/ 2);
              if (!await extend(room, save: save)) break;
              await Future<void>.delayed(pause);
            }
          } finally {
            if (round == _round) {
              await _turn(room, () async {
                final log = await open(room);
                if (log.complete) _whole.add(room.id);
                await _save(room, log);
              });
            }
          }
          if (round != _round) return;
        } catch (e) {
          Logs().w('One chat could not be prepared for the search', e);
        }
        if (!held && _users == 0) _logs.remove(room.id)?.ignore();
      }
      if (await on()) await _tidy(rooms);
    } finally {
      _building = false;
    }
  }

  /// Verlassene Chats sollen nicht liegen bleiben.
  Future<void> _tidy(List<Room> rooms) async {
    final key = _key();
    if (key == null) return;
    final keep = {for (final r in rooms) _name(key, r.id)};
    for (final n in await _files.names()) {
      if (!keep.contains(n)) await _files.delete(n);
    }
  }

  /// Beim Abmelden.
  Future<void> clear() async {
    _round++;
    _forget?.cancel();
    await _sub?.cancel();
    _sub = null;
    _logs.clear();
    _fresh.clear();
    _retried.clear();
    _whole.clear();
    if (_key() == null) return;
    try {
      for (final n in await _files.names()) {
        await _files.delete(n);
      }
    } catch (e) {
      Logs().w('Search index not removed', e);
    }
  }
}
