import 'package:matrix/matrix.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'media.dart';

/// Vorschau eines Links, wie sie das Netzwerk mitgeschickt hat. Die App ruft die Seite dafür nicht auf.
class LinkPreview {
  LinkPreview._(this.url, this.title, this.text, this._image, this.ratio);
  final Uri url;
  final String title, text;

  /// Inhalt einer Bildnachricht mit dem Vorschaubild.
  final Map<String, Object?>? _image;
  final double ratio;

  static LinkPreview? of(Event e) {
    final list = e.content['com.beeper.linkpreviews'];
    if (list is! List) return null;
    for (final p in list.whereType<Map<Object?, Object?>>()) {
      String text(String key) => switch (p[key]) { final String s => s.trim(), _ => '' };
      final link = text('matched_url').isEmpty ? text('og:url') : text('matched_url');
      final url = Uri.tryParse(link.contains('://') ? link : 'https://$link');
      if (link.isEmpty || url == null || !const {'http', 'https'}.contains(url.scheme)) continue;
      final file = p['beeper:image:encryption'], plain = text('og:image');
      final hasFile = file is Map && file['url'] is String;
      if (text('og:title').isEmpty && text('og:description').isEmpty && !hasFile && plain.isEmpty) continue;
      num side(String key) => num.tryParse('${p[key]}') ?? 0;
      final w = side('og:image:width'), h = side('og:image:height');
      return LinkPreview._(
          url,
          text('og:title'),
          text('og:description'),
          hasFile || plain.startsWith('mxc://')
              ? {
                  'msgtype': MessageTypes.Image,
                  'body': '',
                  'info': {'mimetype': text('og:image:type')},
                  if (hasFile) 'file': file else 'url': plain,
                }
              : null,
          w > 0 && h > 0 ? (w / h).clamp(0.8, 3).toDouble() : 1.91);
    }
    return null;
  }
}

class LinkPreviewCard extends StatelessWidget {
  const LinkPreviewCard({super.key, required this.event, required this.preview, required this.color, this.small = false});
  final Event event;
  final LinkPreview preview;
  final Color color;

  /// Nur eine Zeile, wenn Vorschauen in diesem Chat eingeklappt sind.
  final bool small;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = preview;
    final host = p.url.host.replaceFirst('www.', '');
    final soft = t.bodySmall?.copyWith(color: color.withValues(alpha: 0.75));
    final image = p._image;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    Widget picture(double ratio, double width) => AspectRatio(
        aspectRatio: ratio,
        child: FutureBuilder(
            future: loadContent(event.room, 'link-${event.eventId}', image!),
            builder: (_, d) => d.data == null
                ? ColoredBox(color: color.withValues(alpha: 0.06), child: const SizedBox.expand())
                : Image.memory(d.data!,
                    cacheWidth: (width * dpr).round(),
                    fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: (_, _, _) => const SizedBox())));
    // Kleine Bilder stehen daneben, große darüber, wie in WhatsApp.
    final wide = image != null && !small && p.ratio > 1.3;
    final words = Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (p.title.isNotEmpty)
            Text(p.title,
                maxLines: small ? 1 : 2,
                overflow: TextOverflow.ellipsis,
                style: t.titleSmall?.copyWith(color: color, fontWeight: FontWeight.w600)),
          if (p.text.isNotEmpty && !small) Text(p.text, maxLines: 2, overflow: TextOverflow.ellipsis, style: soft),
          Text(host, maxLines: 1, overflow: TextOverflow.ellipsis, style: soft),
        ]));
    return Semantics(
        link: true,
        child: Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Material(
                color: color.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(10),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                    onTap: () => launchUrl(p.url, mode: LaunchMode.externalApplication),
                    child: SizedBox(
                        width: 300,
                        child: wide
                            ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [picture(p.ratio, 300), words])
                            : Row(children: [
                                if (image != null && !small) SizedBox(width: 78, child: picture(1, 78)),
                                Expanded(child: words),
                              ]))))));
  }
}
