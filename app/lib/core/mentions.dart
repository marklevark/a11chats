import 'dart:convert';

import 'package:html_unescape/html_unescape.dart';
import 'package:matrix/matrix.dart';
// ignore: implementation_imports
import 'package:matrix/src/utils/markdown.dart';

import 'fuzzy.dart';
import 'networks.dart';

/// Richtet sich die Nachricht an einen selbst, direkt, als Antwort oder an alle?
bool mentionsMe(Event e) => e.mentions.room || e.mentions.userIds.contains(e.room.client.userID?.toString());

/// Gibt es hier jemanden zum Erwähnen, und kann das Netzwerk das?
bool canMention(Room r) {
  if (!r.isGroup) return false;
  final features = r.features;
  if (features == null) return true;
  final level = switch (features['formatting']) { final Map<Object?, Object?> f => f['user_link'], _ => null };
  return level is num && level > 0;
}

/// Mitglieder, die sich erwähnen lassen, soweit sie schon geladen sind.
List<User> mentionable(Room r) => [
      for (final u in r.getParticipants(const [Membership.join]))
        if (u.id != r.client.userID && !u.id.startsWith('@${r.network?.id}bot:') && _name(u).isNotEmpty) u,
    ]..sort((a, b) => _name(a).toLowerCase().compareTo(_name(b).toLowerCase()));

Future<void> loadMentionable(Room r) => r.requestParticipants(const [Membership.join], true, true);

String _name(User u) => u.calcDisplayname().trim();

/// Was gerade hinter einem @ getippt wird, und wo es beginnt.
({int start, String query})? mentionAt(String text, int cursor) {
  if (cursor < 1 || cursor > text.length) return null;
  final at = text.lastIndexOf('@', cursor - 1);
  if (at < 0 || at > 0 && !_edge.hasMatch(text[at - 1])) return null;
  final query = text.substring(at + 1, cursor);
  // Namen dürfen Leerzeichen haben, ganze Sätze sind keine Namen.
  if (query.contains('\n') || query.startsWith(' ') || query.split(' ').length > 3) return null;
  return (start: at, query: query);
}

/// Mitglieder, die zum Getippten passen, der beste Treffer zuerst.
List<User> suggestMentions(List<User> people, String query, {int limit = 6}) {
  final find = Fuzzy(query), start = fold(query);
  final hits = [for (final u in people) if (find.score(_name(u)) case final s?) (u, s)];
  int rank((User, int) h) => h.$2 * 2 + (fold(_name(h.$1)).startsWith(start) ? 0 : 1);
  hits.sort((a, b) => rank(a).compareTo(rank(b)));
  return [for (final (u, _) in hits.take(limit)) u];
}

final _edge = RegExp(r'[\s(\[{"„“,;:!?/-]');
final _word = RegExp(r'[\p{L}\p{N}_]', unicode: true);

/// Stellen im Text, an denen jemand erwähnt wird. Bei gleichen Namen zählt, wer in [picked] gewählt wurde.
List<({int start, int end, String user})> findMentions(String text, List<User> people, [Map<String, String> picked = const {}]) {
  final names = {for (final u in people.reversed) _name(u): u.id.toString(), ...picked};
  // Der längste Name zuerst, sonst träfe „@Anna“ auch „@Anna Lena“.
  final sorted = names.keys.where((n) => n.isNotEmpty).toList()..sort((a, b) => b.length.compareTo(a.length));
  final out = <({int start, int end, String user})>[];
  for (var at = text.indexOf('@'); at >= 0; at = text.indexOf('@', at + 1)) {
    if (at > 0 && !_edge.hasMatch(text[at - 1])) continue;
    for (final n in sorted) {
      final end = at + 1 + n.length;
      if (!text.startsWith(n, at + 1) || end < text.length && _word.hasMatch(text[end])) continue;
      out.add((start: at, end: end, user: names[n]!));
      break;
    }
  }
  return out;
}

/// Inhalt einer Textnachricht mit Formatierung und Erwähnungen, wie die Bridges sie erwarten.
Map<String, dynamic> textContent(Room room, String text, {Map<String, String> picked = const {}, Event? inReplyTo}) {
  final found = canMention(room) ? findMentions(text, mentionable(room), picked) : const <({int start, int end, String user})>[];
  // Die Namen dürfen nicht als Formatierung gelesen werden, deshalb stehen solange Platzhalter da.
  final marked = StringBuffer();
  var pos = 0;
  for (final (i, m) in found.indexed) {
    marked..write(text.substring(pos, m.start))..write('\uE000$i\uE001');
    pos = m.end;
  }
  marked.write(text.substring(pos));
  var html = markdown('$marked',
      convertLinebreaks: room.client.convertLinebreaksInFormatting, enableLatex: room.client.enableLatexMarkdown);
  final plain = HtmlUnescape().convert(html.replaceAll(RegExp(r'<br ?/>\n?'), '\n')) == '$marked';
  html = html.replaceAllMapped(RegExp('\uE000(\\d+)\uE001'), (x) {
    final m = found[int.parse(x[1]!)];
    return '<a href="https://matrix.to/#/${m.user}">${htmlEscape.convert(text.substring(m.start, m.end))}</a>';
  });
  final users = {for (final m in found) m.user, ?inReplyTo?.senderId.toString()};
  return {
    'msgtype': MessageTypes.Text,
    'body': text,
    if (!plain || found.isNotEmpty) ...{'format': 'org.matrix.custom.html', 'formatted_body': html},
    if (users.isNotEmpty) 'm.mentions': {'user_ids': users.toList()},
  };
}
