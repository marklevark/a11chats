import 'package:matrix/matrix.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/i18n.dart';
import '../core/networks.dart';
import '../core/search.dart' show linkOf, linkPattern;

/// Text, in dem sich Links antippen lassen.
List<InlineSpan> linkSpans(String text, TextStyle? style) {
  final spans = <InlineSpan>[];
  var pos = 0;
  for (final m in linkPattern.allMatches(text)) {
    spans.add(TextSpan(text: text.substring(pos, m.start)));
    final url = linkOf(m);
    spans.add(WidgetSpan(
        alignment: PlaceholderAlignment.baseline,
        baseline: TextBaseline.alphabetic,
        child: InkWell(
            onTap: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
            child: Text(url, style: style?.copyWith(decoration: TextDecoration.underline)))));
    pos = m.start + url.length;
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
