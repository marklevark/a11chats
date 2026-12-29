import 'package:matrix/matrix.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/i18n.dart';
import '../core/link_draft.dart';
import '../motion.dart';
import 'media.dart';

/// Vorschau eines Links, wie sie an der Nachricht hängt. Die App ruft die Seite dafür nicht auf.
class LinkPreview {
  LinkPreview._(this.url, this.title, this.text, this._image, this.ratio);
  final Uri url;
  final String title, text;

  /// Inhalt einer Bildnachricht mit dem Vorschaubild.
  final Map<String, Object?>? _image;
  final double ratio;

  static LinkPreview? of(Event e) {
    final list = e.content[previewKey];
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

/// Die Vorschau zum Weiterverwenden, wenn man eine Nachricht bearbeitet.
LinkDraft? sentDraft(Event e) {
  final p = LinkPreview.of(e);
  final raw = keptPreviews(e.content, e.text)?.first;
  if (p == null || raw is! Map) return null;
  return LinkDraft.sent(raw['matched_url'] as String, raw.cast<String, Object?>(),
      title: p.title, text: p.text, picture: p._image == null ? null : loadContent(e.room, 'link-${e.eventId}', p._image));
}

/// Beim Schreiben: die Vorschau, die mitgeschickt wird. Leer, solange es keine gibt.
class LinkDraftCard extends StatelessWidget {
  const LinkDraftCard(this.watcher, {super.key, this.margin = const EdgeInsets.fromLTRB(8, 8, 8, 0)});
  final LinkWatcher watcher;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: watcher,
      builder: (context, _) {
        final s = Theme.of(context).colorScheme, t = Theme.of(context).textTheme;
        final size = Motion.of(context, Motion.calm, ms: 160);
        final draft = watcher.draft;
        final host = Uri.tryParse(watcher.url ?? '')?.host.replaceFirst('www.', '') ?? '';
        final soft = t.bodySmall?.copyWith(color: s.onSurfaceVariant);
        Widget line(String text, TextStyle? style) => Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: style);
        return AnimatedSize(
            duration: size.time,
            curve: size.curve,
            alignment: Alignment.topCenter,
            child: draft == null && !watcher.loading
                ? const SizedBox(width: double.infinity)
                : Container(
                    margin: margin,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(color: s.surfaceContainerHigh, borderRadius: BorderRadius.circular(14)),
                    child: Row(children: [
                      if (draft?.picture case final picture?)
                        SizedBox.square(
                            dimension: 64,
                            child: FutureBuilder(
                                future: picture,
                                builder: (_, d) => d.data == null
                                    ? const SizedBox()
                                    : Image.memory(d.data!,
                                        cacheHeight: (64 * MediaQuery.devicePixelRatioOf(context)).round(),
                                        fit: BoxFit.cover,
                                        gaplessPlayback: true,
                                        errorBuilder: (_, _, _) => const SizedBox())))
                      else if (draft == null)
                        const Padding(
                            padding: EdgeInsets.only(left: 14),
                            child: SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)))
                      else
                        Padding(
                            padding: const EdgeInsets.only(left: 12), child: Icon(Icons.link, size: 20, color: s.primary)),
                      const SizedBox(width: 12),
                      Expanded(
                          child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                if (draft == null)
                                  line(tr('Loading link preview …'), t.bodyMedium)
                                else ...[
                                  if (draft.title.isNotEmpty)
                                    line(draft.title, t.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                                  if (draft.text.isNotEmpty) line(draft.text, soft),
                                ],
                                line(host, soft),
                              ]))),
                      IconButton(
                          tooltip: tr('Send without preview'),
                          icon: const Icon(Icons.close, size: 20),
                          onPressed: watcher.close),
                    ])));
      });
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
