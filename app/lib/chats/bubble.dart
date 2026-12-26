import 'package:matrix/matrix.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/format.dart';
import '../theme.dart';
import 'media.dart';

String? reactionKey(Event e) => e.content.tryGetMap<String, Object?>('m.relates_to')?.tryGet<String>('key');

final _link = RegExp(r'https?://[^\s<>"]+', caseSensitive: false);

class MessageBubble extends StatelessWidget {
  const MessageBubble(
      {super.key,
      required this.event,
      required this.timeline,
      required this.theme,
      required this.first,
      required this.showName,
      required this.onReply,
      required this.onActions,
      required this.onReact});
  final Event event;
  final Timeline timeline;
  final ThemeSettings theme;

  /// Erste Nachricht einer Folge derselben Person.
  final bool first;
  final bool showName;
  final VoidCallback onReply, onActions;
  final void Function(String) onReact;

  bool get _own => event.senderId == event.room.client.userID;

  /// Gelesen ist eine Nachricht auch, wenn eine spätere gelesen wurde.
  bool get _read {
    for (final e in timeline.events) {
      if (e.receipts.any((r) => r.user.id != event.room.client.userID)) return true;
      if (e.eventId == event.eventId) return false;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final s = t.colorScheme;
    final bg = _own ? s.primaryContainer : s.surface;
    final fg = _own ? s.onPrimaryContainer : s.onSurface;
    final display = event.getDisplayEvent(timeline);
    final edited = event.hasAggregatedEvents(timeline, RelationshipTypes.edit);
    final reactions = <String, ({int count, bool mine})>{};
    for (final r in event.aggregatedEvents(timeline, RelationshipTypes.reaction)) {
      final k = reactionKey(r);
      if (k == null || r.redacted) continue;
      final old = reactions[k];
      reactions[k] =
          (count: (old?.count ?? 0) + 1, mine: (old?.mine ?? false) || r.senderId == event.room.client.userID);
    }
    const big = Radius.circular(16), small = Radius.circular(4);
    final meta = t.textTheme.labelSmall?.copyWith(color: fg.withValues(alpha: 0.75));

    return Dismissible(
      key: ValueKey('s${event.eventId}'),
      direction: DismissDirection.startToEnd,
      dismissThresholds: const {DismissDirection.startToEnd: 0.2},
      background: Container(
          alignment: Alignment.centerLeft, padding: const EdgeInsets.only(left: 20), child: const Icon(Icons.reply)),
      confirmDismiss: (_) async {
        onReply();
        return false;
      },
      child: Align(
        alignment: _own ? Alignment.centerRight : Alignment.centerLeft,
        child: Padding(
          padding: EdgeInsets.fromLTRB(12, first ? 8 : 2, 12, 0),
          child: Column(crossAxisAlignment: _own ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
            GestureDetector(
              onLongPress: onActions,
              onSecondaryTap: onActions,
              child: Container(
                constraints: BoxConstraints(maxWidth: (MediaQuery.sizeOf(context).width * 0.8).clamp(0, 520)),
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.only(
                        topLeft: big, topRight: big, bottomLeft: _own ? big : small, bottomRight: _own ? small : big)),
                child: IntrinsicWidth(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (showName && first && !_own)
                      Padding(
                          padding: const EdgeInsets.only(bottom: 2),
                          child: Text(event.senderFromMemoryOrFallback.calcDisplayname(),
                              style: t.textTheme.labelLarge?.copyWith(color: s.primary))),
                    if (event.inReplyToEventId() != null) _Quote(event: event, timeline: timeline, color: fg),
                    _content(display, t, fg),
                    Align(
                        alignment: Alignment.centerRight,
                        child: Row(mainAxisSize: MainAxisSize.min, spacing: 4, children: [
                          if (edited) Text('bearbeitet', style: meta),
                          Text(clock(event.originServerTs), style: meta),
                          if (_own) _status(s, fg),
                        ])),
                  ]),
                ),
              ),
            ),
            if (reactions.isNotEmpty)
              Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Wrap(spacing: 4, children: [
                    for (final MapEntry(:key, :value) in reactions.entries)
                      InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => onReact(key),
                          child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                  color: value.mine ? s.secondaryContainer : s.surface,
                                  borderRadius: BorderRadius.circular(10)),
                              child: Text(value.count > 1 ? '$key ${value.count}' : key))),
                  ])),
          ]),
        ),
      ),
    );
  }

  Widget _status(ColorScheme s, Color fg) {
    final (icon, label, color) = switch (event.status) {
      EventStatus.error => (Icons.error_outline, 'nicht gesendet', s.error),
      EventStatus.sending => (Icons.schedule, 'wird gesendet', fg),
      _ when _read => (Icons.done_all, 'gelesen', s.primary),
      _ => (Icons.done, 'gesendet', fg),
    };
    return Icon(icon, size: 15, color: color, semanticLabel: label);
  }

  Widget _content(Event e, ThemeData t, Color fg) {
    final style = t.textTheme.bodyLarge?.copyWith(color: fg);
    final soft = style?.copyWith(fontStyle: FontStyle.italic, color: fg.withValues(alpha: 0.75));
    if (event.redacted) return Text('Nachricht gelöscht', style: soft);
    if (e.type == EventTypes.Encrypted || e.messageType == MessageTypes.BadEncrypted) {
      return Text('Diese Nachricht kann noch nicht entschlüsselt werden.', style: soft);
    }
    if (e.hasAttachment) return MediaContent(event: e, color: fg);
    if (e.type.contains('poll.start')) return PollContent(event: event, timeline: timeline, color: fg);
    final text = e.messageType == MessageTypes.Location ? 'Standort: ${e.body}' : e.plaintextBody;
    final spans = <InlineSpan>[];
    var pos = 0;
    for (final m in _link.allMatches(text)) {
      spans.add(TextSpan(text: text.substring(pos, m.start)));
      final url = m[0]!;
      spans.add(WidgetSpan(
          alignment: PlaceholderAlignment.baseline,
          baseline: TextBaseline.alphabetic,
          child: InkWell(
              onTap: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
              child: Text(url, style: style?.copyWith(decoration: TextDecoration.underline)))));
      pos = m.end;
    }
    spans.add(TextSpan(text: text.substring(pos)));
    return Text.rich(TextSpan(children: spans), style: style);
  }
}

class _Quote extends StatelessWidget {
  const _Quote({required this.event, required this.timeline, required this.color});
  final Event event;
  final Timeline timeline;
  final Color color;
  @override
  Widget build(BuildContext context) => FutureBuilder(
      future: event.getReplyEvent(timeline),
      builder: (context, d) {
        final e = d.data?.getDisplayEvent(timeline);
        final t = Theme.of(context).textTheme;
        return Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(8)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(e?.senderFromMemoryOrFallback.calcDisplayname() ?? '…', style: t.labelMedium?.copyWith(color: color)),
              Text(e == null ? '' : preview(e),
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: t.bodySmall?.copyWith(color: color)),
            ]));
      });
}
