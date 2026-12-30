import 'package:matrix/matrix.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/i18n.dart';
import '../core/networks.dart';
import '../core/search.dart' show linkOf, linkPattern;

/// Endungen, an denen eine Adresse ohne https:// erkannt wird.
const _endings = 'com|org|net|info|biz|eu|de|at|ch|li|lu|fr|nl|uk|pl|cz|dk|io|ai|app|dev|gov|edu|tv|xyz|shop|blog|cloud|wiki';

/// Diese sind auch Wörter oder stehen oft nach einem vergessenen Leerzeichen.
/// Hier muss ein Pfad folgen, wie bei youtu.be/abc.
const _wordEndings = 'be|me|it|es|us|co|gl|ly|gg|to|so|im|am|is|in|no|se|fm|sh|st|page|link|site|store|online|live|news|club';

/// Web-Adressen mit und ohne https://, E-Mail-Adressen und alles, was eine Telefonnummer sein könnte.
final _tappable = () {
  const part = r'[^\s<>"()\[\]]|\([^\s<>"()\[\]]*\)|\[[^\s<>"()\[\]]*\]';
  // Mit Obergrenzen, sonst dauert ein langer Text ohne Leerzeichen zu lange.
  const name = r'(?:[\p{L}\p{N}\-]{1,63}\.){1,8}';
  const end = r'(?!\.?[\p{L}\p{N}_@\-])';
  const space = r'[ \u00a0\u202f]';
  const dash = r'[\-\u2010\u2011\u2013/]';
  return RegExp(
      '(?<url>${linkPattern.pattern})'
      '|(?<mail>[\\p{L}\\p{N}][\\p{L}\\p{N}._+\\-]{0,63}@$name\\p{L}{2,}$end)'
      '|(?<bare>(?:www\\.$name\\p{L}{2,}|$name(?:$_endings))$end(?::\\d{2,5})?(?:[/?#](?:$part)*)?'
      '|$name(?:$_wordEndings)/(?:$part)+)'
      // Mit Ländervorwahl, mit Ortsvorwahl oder in amerikanischer Schreibweise.
      '|(?<phone>(?:(?:\\+|00)[1-9]\\d*(?:$space?\\(\\d{1,5}\\))?|\\(0[1-9]\\d{0,4}\\)|0[1-9])'
      '(?:(?:$space?$dash$space?|$space|\\.)?\\d)*'
      '|(?:\\(\\d{3}\\)$space?|\\d{3}-)\\d{3}-\\d{4})'
      // Überlange Wörter am Stück überspringen, statt sie an jeder Stelle neu zu prüfen.
      '|(?:(?!https?:)[\\p{L}\\p{N}\\-]){64,}',
      caseSensitive: false,
      unicode: true);
}();

/// Steht das direkt davor, liegt der Treffer mitten in etwas anderem, etwa
/// einem Benutzernamen, einem Dateipfad oder einer Bestellnummer.
final _inside = RegExp(r'[\p{L}\p{N}_@/=#+\-]$|[\p{L}\p{N}_\-]\.$', unicode: true);

/// Bei Nummern auch Kommazahlen, Uhrzeiten, IBANs und Kartennummern.
final _insideNumber = RegExp(r'\d[.,:]$|\d{3} $|[A-Z]{2}\d\d $');
final _date = RegExp(r'^\d{1,2}[\-/.]\d{1,2}[\-/.](?:\d{4}|\d{2})(?!\d)');
final _group = RegExp(r'[ \u00a0\u202f](\d+)');
final _goesOn = RegExp(r'^(?:[\p{L}\p{N}_@]|[:,.\-]\d)', unicode: true);

String _digits(String s) => s.replaceAll(RegExp(r'\D'), '');

/// Die Telefonnummer am Anfang von [text], oder null, wenn es eher etwas anderes ist.
String? _phoneOf(String text, String after) {
  // Ab zehn Ziffern kann nach einem Leerzeichen schon etwas Neues kommen:
  // eine kurze Zahl aus dem Satz oder die nächste Nummer.
  for (final m in _group.allMatches(text)) {
    final before = text.substring(0, m.start), next = m[1]!;
    final count = _digits(before).length;
    if (count > 15) return null;
    if (count < 10) continue;
    if (next.length > 3 && next.startsWith('0') || next.length < 3 && RegExp(r'\d{6}$').hasMatch(before)) {
      text = before;
      after = '';
      break;
    }
  }
  final count = _digits(text).length;
  return count < 9 || count > 15 || _date.hasMatch(text) || _goesOn.hasMatch(after) ? null : text;
}

/// Mit Ländervorwahl wählt man das (0) in +49 (0)170 nicht mit.
Uri _dial(String phone) {
  final plus = phone.startsWith('+');
  final number = plus || phone.startsWith('00') ? phone.replaceFirst('(0)', '') : phone;
  return Uri(scheme: 'tel', path: '${plus ? '+' : ''}${_digits(number)}');
}

/// Links, E-Mail-Adressen und Telefonnummern in [text] und wo sie anfangen. Links ohne https://
/// zählen nur hier, Vorschau und Suche bleiben bei [linkPattern].
Iterable<({int start, String shown, Uri uri})> tappable(String text) sync* {
  for (final m in _tappable.allMatches(text)) {
    final before = text.substring(m.start < 6 ? 0 : m.start - 6, m.start);
    String? shown;
    Uri? uri;
    if (m.namedGroup('url') != null) {
      shown = linkOf(m);
      uri = Uri.tryParse(shown);
    } else if (_inside.hasMatch(before)) {
      continue;
    } else if (m.namedGroup('mail') != null) {
      shown = m[0]!;
      uri = Uri(scheme: 'mailto', path: shown);
    } else if (m.namedGroup('bare') != null) {
      shown = linkOf(m);
      uri = Uri.tryParse('https://$shown');
    } else if (m.namedGroup('phone') != null && !_insideNumber.hasMatch(before)) {
      shown = _phoneOf(m[0]!, text.substring(m.end));
      uri = shown == null ? null : _dial(shown);
    }
    if (shown != null && uri != null) yield (start: m.start, shown: shown, uri: uri);
  }
}

/// Text, in dem sich Links, E-Mail-Adressen und Telefonnummern antippen lassen.
/// Eine Nummer öffnet die Telefon-App, angerufen wird erst dort.
List<InlineSpan> linkSpans(String text, TextStyle? style) {
  final spans = <InlineSpan>[];
  var pos = 0;
  for (final (:start, :shown, :uri) in tappable(text)) {
    spans.add(TextSpan(text: text.substring(pos, start)));
    spans.add(WidgetSpan(
        alignment: PlaceholderAlignment.baseline,
        baseline: TextBaseline.alphabetic,
        child: InkWell(
            onTap: () => launchUrl(uri, mode: LaunchMode.externalApplication),
            child: Text(shown, style: style?.copyWith(decoration: TextDecoration.underline)))));
    pos = start + shown.length;
  }
  return spans..add(TextSpan(text: text.substring(pos)));
}

/// Ein Beitrag, Reel oder eine Story, in Instagram oder Facebook an einen Chat
/// geschickt. Die Bridge macht daraus ein Bild mit dem Link als Text.
class SharedPost {
  SharedPost._(this.url, this.rest);
  final Uri url;

  /// Was außer dem Link noch im Text steht, oft nichts.
  final String rest;

  /// So schreibt die Bridge den Link, in einer eigenen Zeile: [kurz](vollständig).
  static final _line = RegExp(r'^\[(https?://[^\s\]]+)\]\((https?://\S+)\)[ \t]*$', multiLine: true);

  static SharedPost? of(Event e) {
    if (e.redacted || e.type != EventTypes.Message) return null;
    final text = e.text;
    for (final m in _line.allMatches(text)) {
      final shown = Uri.tryParse(m[1]!), url = Uri.tryParse(m[2]!);
      // Führt der Link woanders hin, als dasteht, bleibt der Text, wie er ist.
      if (shown == null || url == null || shown.host != url.host || shown.path != url.path) continue;
      if (e.hasAttachment || _kind(url) != null) return SharedPost._(url, _without(text, m.start, m.end));
    }
    // Facebook hängt den Link ohne Klammern an.
    final link = e.content.tryGet<String>('external_url')?.trim() ?? '';
    final url = Uri.tryParse(link);
    if (!e.hasAttachment || url == null || !const {'http', 'https'}.contains(url.scheme) || url.host.isEmpty) return null;
    final body = text.trimRight(), at = body.length - link.length;
    if (!body.endsWith(link) || at > 0 && body[at - 1] != '\n') return null;
    return SharedPost._(url, _without(body, at, body.length));
  }

  static String _without(String text, int start, int end) =>
      [text.substring(0, start).trim(), text.substring(end).trim()].where((s) => s.isNotEmpty).join('\n\n');

  static String? _kind(Uri url) {
    if (!RegExp(r'(^|\.)(instagram|facebook)\.com$').hasMatch(url.host)) return null;
    final parts = url.pathSegments;
    bool has(Set<String> names) => parts.any(names.contains);
    if (has(const {'stories'})) return 'story';
    if (has(const {'reel', 'reels'})) return 'reel';
    return has(const {'p', 'tv', 'posts'}) ? 'post' : null;
  }

  /// Bei fremden Seiten steht die Adresse dabei, damit klar ist, wohin es geht.
  String get label => switch (_kind(url)) {
        'story' => tr('View story'),
        'reel' => tr('View reel'),
        'post' => tr('View post'),
        _ => tr('Open {0}', [url.host.replaceFirst('www.', '')]),
      };
}

/// In Instagram oder Facebook geteilt, statt selbst als Foto oder Video geschickt. Die Bridge
/// nennt dort nur bei Geteiltem eine Adresse. Andere Bridges tun das auch bei normalen Nachrichten.
bool isShared(Event e) =>
    e.content.containsKey('external_url') && const {'instagram', 'facebook'}.contains(e.room.network?.id);

/// Öffnet den Beitrag in der App des Netzwerks oder im Browser.
class PostButton extends StatelessWidget {
  const PostButton(this.post, {super.key, required this.color});
  final SharedPost post;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
      link: true,
      child: TextButton.icon(
          style: TextButton.styleFrom(
              foregroundColor: color,
              iconColor: color,
              backgroundColor: color.withValues(alpha: 0.1),
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap),
          onPressed: () => launchUrl(post.url, mode: LaunchMode.externalApplication),
          icon: const Icon(Icons.open_in_new, size: 16),
          label: Text(post.label, maxLines: 1, overflow: TextOverflow.ellipsis)));
}
