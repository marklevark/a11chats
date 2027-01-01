import 'dart:async';
import 'dart:convert';

import 'package:matrix/matrix.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'networks.dart';

// When others read something. Added in this fork.

/// Up to [event], at [ts].
typedef ReadTime = ({String event, String user, int ts});

/// The server only keeps the newest receipt of every person. For older messages to keep their time, this
/// device remembers the receipts as they arrive. Nothing of it is sent anywhere.
class ReadTimes {
  ReadTimes(this._client, this._prefs) {
    _sub = _client.onSync.stream.listen((s) {
      for (final MapEntry(key: room, value: update) in (s.rooms?.join ?? const <String, JoinedRoomUpdate>{}).entries) {
        final found = <ReadTime>[
          for (final e in update.ephemeral ?? const <BasicEvent>[])
            if (e.type == 'm.receipt')
              for (final MapEntry(key: event, value: types) in ReceiptEventContent.fromJson(e.content).receipts.entries)
                for (final MapEntry(key: user, value: data) in (types[ReceiptType.mRead] ?? const <String, ReceiptData>{}).entries)
                  (event: '$event', user: user, ts: data.originServerTs),
        ];
        if (found.isNotEmpty) _add(room, found);
      }
    });
  }
  static final of = Expando<ReadTimes>();
  static const _prefix = 'readTimes.', _most = 200;
  final Client _client;
  final SharedPreferences _prefs;
  late final StreamSubscription<SyncUpdate> _sub;
  final _known = <String, List<ReadTime>>{};

  /// Oldest first.
  List<ReadTime> inRoom(String room) => _known[room] ??= _load(room);

  List<ReadTime> _load(String room) {
    try {
      return [
        for (final x in jsonDecode(_prefs.getString('$_prefix$room') ?? '[]') as List)
          if (x case [final String event, final String user, final int ts]) (event: event, user: user, ts: ts),
      ];
    } catch (_) {
      // Overwritten with the next receipt.
      return [];
    }
  }

  /// What the device already knows, before newer receipts replace it.
  void keep(Iterable<Room> rooms) {
    for (final r in rooms) {
      final state = r.receiptState;
      final found = <ReadTime>[
        for (final t in [state.global, ?state.mainThread])
          for (final MapEntry(key: user, value: x) in t.otherUsers.entries) (event: '${x.eventId}', user: user, ts: x.ts),
      ];
      if (found.isNotEmpty) _add(r.id, found);
    }
  }

  void _add(String room, List<ReadTime> found) {
    final list = inRoom(room), before = list.length;
    final had = {for (final x in list) (x.event, x.user)};
    list.addAll(found.where((x) => x.user != _client.userID && !isAutomatic(x.user) && had.add((x.event, x.user))));
    if (list.length == before) return;
    if (list.length > _most) list.removeRange(0, list.length - _most);
    _prefs.setString('$_prefix$room', jsonEncode([for (final x in list) [x.event, x.user, x.ts]])).ignore();
  }

  Future<void> clear() async {
    _known.clear();
    for (final k in _prefs.getKeys().where((k) => k.startsWith(_prefix)).toList()) {
      await _prefs.remove(k);
    }
  }

  void dispose() => _sub.cancel().ignore();
}
