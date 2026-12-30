import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/emojis.dart';
import 'fuzzy.dart';
import 'i18n.dart';

/// Mit und ohne dieses Zeichen ist es dasselbe Emoji, Netzwerke schreiben es verschieden.
String plainEmoji(String s) => s.replaceAll('\uFE0F', '');

class Emoji {
  const Emoji(this.text, [this._toned]);
  final String text;
  final String? _toned;

  /// Dasselbe Emoji in allen Hauttönen, leer, wenn es keine gibt.
  List<String> get tones => [
        if (_toned case final t?)
          for (var tone = 0x1F3FB; tone <= 0x1F3FF; tone++) t.replaceAll('~', String.fromCharCode(tone)),
      ];
}

/// Alle Emojis nach Gruppen, in der üblichen Reihenfolge.
final Map<String, List<Emoji>> emojis = {
  for (final MapEntry(:key, :value) in emojiGroups.entries)
    key: [
      for (final e in value.split(' '))
        switch (e.split('|')) { [final text, final toned] => Emoji(text, toned), _ => Emoji(e) },
    ],
};

final _known = {
  for (final e in emojis.values.expand((g) => g))
    for (final text in [e.text, ...e.tones]) plainEmoji(text): text == e.text ? e : Emoji(text, e._toned),
};

/// Das Emoji zu [text], auch wenn es nicht in der Liste steht.
Emoji emojiOf(String text) => _known[plainEmoji(text)] ?? Emoji(text);

/// Name und Suchwörter je Emoji, für die Suche vereinfacht.
final _words = <String, List<(String, String)>>{};

List<(String, String)> _wordsIn(String language) => _words[language] ??= [
      for (final line in (emojiNames[language] ?? '').split('\n'))
        switch (fold(line).split('|')) { [final name, final more] => (name, more), _ => (fold(line), '') },
    ];

/// Sucht in der Sprache der App und auf Englisch, der beste Treffer zuerst.
/// Tippfehler zählen erst, wenn sonst nichts passt.
List<Emoji> searchEmojis(String query) {
  final fuzzy = Fuzzy(query), q = fuzzy.words.join(' ');
  if (fuzzy.isEmpty) return const [];
  final found = <int, List<Emoji>>{};
  final texts = [for (final l in {language, 'en'}) if (emojiNames.containsKey(l)) _wordsIn(l)];
  for (final (i, e) in emojis.values.expand((g) => g).indexed) {
    int? best;
    for (final words in texts) {
      final (name, more) = words[i];
      final rank = name == q
          ? 0
          : name.startsWith(q)
              ? 1
              : name.contains(' $q')
                  ? 2
                  : ' $more'.contains(' $q')
                      ? 3
                      : switch (fuzzy.scoreFolded('$name $more')) { final s? => 4 + s, null => null };
      if (rank != null && (best == null || rank < best)) best = rank;
    }
    if (best != null) (found[best] ??= []).add(e);
  }
  final ranks = found.keys.toList()..sort();
  return [for (final r in ranks) if (r < 5 || r == ranks.first) ...found[r]!];
}

/// Zuletzt ausgewählte Emojis, das neueste zuerst. Sie bleiben auf diesem Gerät.
class RecentEmojis {
  RecentEmojis(this._prefs);
  static final of = Expando<RecentEmojis>();
  static const _key = 'recentEmojis', _most = 21;
  final SharedPreferences _prefs;

  List<String> get all => _prefs.getStringList(_key) ?? const [];

  void add(String emoji) =>
      _prefs.setStringList(_key, [emoji, ...all.where((e) => e != emoji)].take(_most).toList()).ignore();

  Future<void> clear() => _prefs.remove(_key);
}
