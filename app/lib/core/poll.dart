import 'package:matrix/matrix.dart';

import '../api.dart';
import 'networks.dart';

/// Eine Umfrage samt Auszählung.
///
/// Die Bridges schicken Umfragen als normale Textnachricht, die Umfrage selbst hängt
/// unsichtbar daran. Das SDK erkennt nur solche mit eigenem Ereignistyp, wie sie die
/// App selbst verschickt. Hier geht beides.
class Poll {
  const Poll._(this.question, this.answers, this.most);

  final String question;
  final List<({String id, String text})> answers;

  /// So viele Antworten darf jede Person wählen.
  final int most;

  static Poll? of(Event e) {
    if (e.redacted || e.type != EventTypes.Message && e.type != PollEventContent.startType) return null;
    final start = e.content[PollEventContent.startType];
    if (start is! Map) return null;
    final question = _text(start['question']), list = start['answers'], most = start['max_selections'];
    if (question == null || list is! List) return null;
    final answers = [
      for (final a in list)
        if (a is Map)
          if ((a['id'], _text(a)) case (final String id, final String text)) (id: id, text: text),
    ];
    if (answers.isEmpty) return null;
    return Poll._(question, answers, most is int && most > 0 ? most : 1);
  }

  static String? _text(Object? o) => switch (o) {
        {PollEventContent.mTextJsonKey: final String s} || {'body': final String s} => s,
        _ => null,
      };

  /// Frage und Antworten zum Kopieren.
  String get text => [question, for (final a in answers) '- ${a.text}'].join('\n');

  /// Was nach einem Tipp auf [id] gewählt ist, null wenn es zu viele wären.
  Set<String>? toggle(Set<String> chosen, String id) {
    if (chosen.contains(id)) return {...chosen}..remove(id);
    if (most == 1) return {id};
    return chosen.length < most ? {...chosen, id} : null;
  }
}

/// Stand einer Umfrage: je Person zählt die letzte Stimme vor dem Ende.
class PollResult {
  PollResult(Event poll, Timeline timeline) {
    final own = poll.room.client.userID;
    final related = timeline.aggregatedEvents[poll.eventId]?[RelationshipTypes.reference] ?? const <Event>{};
    DateTime? end;
    for (final e in related) {
      if (e.type != PollEventContent.endType || e.redacted || !_mayEnd(e, poll)) continue;
      if (end == null || e.originServerTs.isBefore(end)) end = e.originServerTs;
    }
    ended = end != null;

    final last = <String, Event>{};
    Event? tried;
    for (final e in related) {
      if (e.type != PollEventContent.responseType || e.redacted) continue;
      if (end != null && e.originServerTs.isAfter(end)) continue;
      if (e.senderId == own && (tried == null || !e.originServerTs.isBefore(tried.originServerTs))) tried = e;
      if (_failed(e, timeline)) continue;
      final old = last[e.senderId];
      if (old == null || !e.originServerTs.isBefore(old.originServerTs)) last[e.senderId] = e;
    }
    failed = tried != null && _failed(tried, timeline);
    for (final MapEntry(key: who, value: e) in last.entries) {
      final answers = e.content.tryGetMap<String, Object?>(PollEventContent.responseType)?['answers'];
      final chosen = {if (answers is List) ...answers.whereType<String>()};
      if (chosen.isEmpty) continue;
      if (who == own) mine = chosen;
      voters++;
      for (final id in chosen) {
        _count[id] = (_count[id] ?? 0) + 1;
      }
    }
  }

  final _count = <String, int>{};
  Set<String> mine = const {};
  int voters = 0;
  late final bool ended;

  /// Die eigene letzte Stimme ist nicht angekommen, es gilt die davor.
  late final bool failed;

  int votes(String id) => _count[id] ?? 0;

  static bool _mayEnd(Event e, Event poll) =>
      e.senderId == poll.senderId ||
      e.senderFromMemoryOrFallback.powerLevel.level >=
          (e.room.getState(EventTypes.RoomPowerLevels)?.content.tryGet<int>('redact') ?? 50);

  /// Nicht beim Server angekommen, oder die Bridge meldet, dass das Netzwerk sie nicht nahm.
  static bool _failed(Event vote, Timeline timeline) =>
      vote.status.isError ||
      (timeline.aggregatedEvents[vote.eventId]?[RelationshipTypes.reference] ?? const <Event>{}).any(
          (e) => e.type == 'com.beeper.message_send_status' && '${e.content['status']}'.startsWith('FAIL'));
}

extension PollVoting on Event {
  /// Nennt das Netzwerk Umfragen gar nicht, zeigt die Bridge sie nur an und nimmt keine Stimmen entgegen.
  bool get canVote =>
      status.isSent &&
      room.canSendEvent(PollEventContent.responseType) &&
      (room.features?.containsKey('poll') ?? true);

  /// Ersetzt die eigene Stimme. Ohne [answers] wird sie zurückgenommen.
  Future<void> vote(Set<String> answers) => room.sendEvent({
        'm.relates_to': {'rel_type': RelationshipTypes.reference, 'event_id': eventId},
        PollEventContent.responseType: {'answers': answers.toList()},
      }, type: PollEventContent.responseType);
}

/// Fragt das Netzwerk nach dem Stand einer Umfrage. Telegram und Discord melden nicht jede
/// Stimme einzeln, dort zählt nur diese Angabe.
class PollCounter {
  PollCounter(this._api);
  final Api _api;
  final _known = <String, (DateTime, Future<PollCounts?>)>{};

  /// Beim Blättern erscheint dieselbe Umfrage oft mehrmals, dann reicht der letzte Stand.
  static const _fresh = Duration(seconds: 30);

  /// Der Zähler eines angemeldeten Kontos.
  static final of = Expando<PollCounter>();

  /// Null, wenn die Stimmen einzeln ankommen oder die Bridge nichts sagen kann.
  Future<PollCounts?> count(Event poll, {bool refresh = false}) async {
    final net = poll.room.network;
    if (net == null || !poll.status.isSynced || poll.room.features?['poll_results_api'] != true) return null;
    final old = _known[poll.eventId];
    if (!refresh && old != null && DateTime.now().difference(old.$1) < _fresh) return old.$2;
    final asked = _ask(net.id, poll.eventId, poll.room.login);
    _known[poll.eventId] = (DateTime.now(), asked);
    return asked;
  }

  Future<PollCounts?> _ask(String network, String event, String? login) async {
    try {
      return await _api.pollCounts(network, event, login: login);
    } on ApiException catch (e) {
      Logs().w('Poll results not available', e);
      return null;
    }
  }
}
