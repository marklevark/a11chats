import 'package:matrix/matrix.dart' hide Visibility;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/format.dart';
import '../theme.dart';
import 'media.dart';
import '../core/i18n.dart';

String? reactionKey(Event e) => e.content.tryGetMap<String, Object?>('m.relates_to')?.tryGet<String>('key');

final _link = RegExp(r'https?://[^\s<>"]+', caseSensitive: false);

enum _Progress { failed, sent, delivered, read }

class MessageBubble extends StatelessWidget {
  const MessageBubble(
      {super.key,
      required this.event,
      required this.timeline,
      required this.theme,
      required this.first,
      required this.showName,
      this.network,
      this.transcript,
      required this.onReply,
      required this.onActions,
      required this.onReact});
  final Event event;
  final Timeline timeline;
  final ThemeSettings theme;

  /// Erste Nachricht einer Folge derselben Person.
  final bool first;
  final bool showName;

  /// Netzwerk, wenn mehrere Chats zusammen angezeigt werden.
  final String? network;
  final String? transcript;
  final VoidCallback? onReply;
  final VoidCallback onActions;
  final void Function(String) onReact;

  bool get _own => event.senderId == event.room.client.userID;

  /// Wie weit eine eigene Nachricht gekommen ist. Was danach gelesen wurde, gilt
  /// auch für sie, und wer später antwortet, hat sie bekommen.
  _Progress get _progress {
    var delivered = false;
    for (final e in timeline.events) {
      if (e.receipts.any((r) => r.user.id != event.room.client.userID)) return _Progress.read;
      if (e.eventId == event.eventId) break;
      if (e.type == EventTypes.Message && e.senderId != event.senderId && event.room.isDirectChat) delivered = true;
    }
    for (final e in event.aggregatedEvents(timeline, RelationshipTypes.reference)) {
      if (e.type != 'com.beeper.message_send_status') continue;
      if ('${e.content['status']}'.startsWith('FAIL')) return _Progress.failed;
      if (e.content['delivered_to_users'] case final List<Object?> users when users.isNotEmpty) delivered = true;
    }
    return delivered ? _Progress.delivered : _Progress.sent;
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final s = t.colorScheme;
    final dark = s.brightness == Brightness.dark;
    final bg = _own ? theme.ownBubble(s) : (dark ? s.surfaceContainerHighest : s.surface);
    final fg = s.onSurface;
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
    final big = Radius.circular(theme.radius);
    const small = Radius.circular(3);
    final meta = t.textTheme.labelSmall?.copyWith(color: fg.withValues(alpha: 0.7));
    final sticker = event.messageType == MessageTypes.Sticker && !event.redacted;
    final info = Row(mainAxisSize: MainAxisSize.min, spacing: 4, children: [
      if (network != null) Text(network!, style: meta),
      if (edited) Text(tr('edited'), style: meta),
      Text(clock(event.originServerTs), style: meta),
      if (_own) _status(s, fg),
    ]);

    return Dismissible(
      key: ValueKey('s${event.eventId}'),
      direction: onReply == null ? DismissDirection.none : DismissDirection.startToEnd,
      dismissThresholds: const {DismissDirection.startToEnd: 0.2},
      background: Container(
          alignment: Alignment.centerLeft, padding: const EdgeInsets.only(left: 20), child: const Icon(Icons.reply)),
      confirmDismiss: (_) async {
        onReply?.call();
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
                padding: sticker ? EdgeInsets.zero : const EdgeInsets.fromLTRB(10, 6, 10, 5),
                decoration: BoxDecoration(
                    color: sticker ? Colors.transparent : bg,
                    borderRadius: BorderRadius.only(
                        topLeft: !_own && first ? small : big,
                        topRight: _own && first ? small : big,
                        bottomLeft: big,
                        bottomRight: big),
                    boxShadow: sticker || dark
                        ? null
                        : [BoxShadow(color: Colors.black.withValues(alpha: 0.08), offset: const Offset(0, 1), blurRadius: 1)]),
                child: IntrinsicWidth(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (showName && first && !_own)
                      Padding(
                          padding: const EdgeInsets.only(bottom: 2),
                          child: Text(event.senderFromMemoryOrFallback.calcDisplayname(),
                              style: t.textTheme.labelLarge?.copyWith(color: _nameColor(dark)))),
                    if (event.inReplyToEventId() != null) _Quote(event: event, timeline: timeline, color: fg),
                    if (_isText(display))
                      Stack(children: [
                        _text(display, t, fg, info),
                        Positioned(right: 0, bottom: 0, child: info),
                      ])
                    else ...[
                      _content(display, t, fg),
                      if (transcript != null)
                        ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 280),
                            child: Text(transcript!, style: t.textTheme.bodyMedium?.copyWith(color: fg))),
                      Align(alignment: Alignment.centerRight, child: info),
                    ],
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

  /// Feste Farbe je Person, damit Gruppen übersichtlich bleiben.
  Color _nameColor(bool dark) => HSLColor.fromAHSL(
          1, (event.senderId.hashCode.abs() % 12) * 30.0, 0.55, dark ? 0.7 : 0.34)
      .toColor();

  Widget _status(ColorScheme s, Color fg) {
    final failed = (Icons.error_outline, tr('not sent'), s.error);
    final (icon, label, color) = switch (event.status) {
      EventStatus.error => failed,
      EventStatus.sending => (Icons.schedule, tr('sending'), fg),
      _ => switch (_progress) {
          _Progress.failed => failed,
          _Progress.sent => (Icons.done, tr('sent'), fg),
          _Progress.delivered => (Icons.done_all, tr('delivered'), fg),
          _Progress.read => (
              Icons.done_all,
              tr('read'),
              s.brightness == Brightness.dark ? const Color(0xFF6CBDF0) : const Color(0xFF1C7FC0)
            ),
        },
    };
    return Icon(icon, size: 15, color: color, semanticLabel: label);
  }

  Widget _content(Event e, ThemeData t, Color fg) {
    final style = t.textTheme.bodyLarge?.copyWith(color: fg);
    final soft = style?.copyWith(fontStyle: FontStyle.italic, color: fg.withValues(alpha: 0.75));
    if (event.redacted) return Text(tr('Message deleted'), style: soft);
    if (e.type == EventTypes.Encrypted || e.messageType == MessageTypes.BadEncrypted) {
      return Text(tr('This message can\'t be decrypted yet.'), style: soft);
    }
    if (e.hasAttachment) return MediaContent(event: e, color: fg);
    if (lostMedia(e) case final lost?) {
      // Nach einer Leerzeile folgt die Bildunterschrift.
      final caption = e.text.split('\n\n').skip(1).join('\n\n');
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisSize: MainAxisSize.min, spacing: 8, children: [
          Icon(Icons.hide_image_outlined, size: 20, color: soft?.color),
          Flexible(child: Text(lost, style: soft)),
        ]),
        if (caption.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(caption, style: style)),
      ]);
    }
    return PollContent(event: event, timeline: timeline, color: fg);
  }

  bool _isText(Event e) =>
      !event.redacted &&
      e.type == EventTypes.Message &&
      e.messageType != MessageTypes.BadEncrypted &&
      !e.hasAttachment &&
      lostMedia(e) == null;

  /// Am Ende bleibt Platz für die Uhrzeit, die unten rechts darüberliegt.
  Widget _text(Event e, ThemeData t, Color fg, Widget info) {
    final style = t.textTheme.bodyLarge?.copyWith(color: fg);
    final text = e.messageType == MessageTypes.Location ? tr('Location: {0}', [e.body]) : e.plaintextBody;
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
    spans
      ..add(TextSpan(text: text.substring(pos)))
      ..add(WidgetSpan(
          child: ExcludeSemantics(
              child: Visibility.maintain(
                  visible: false, child: Padding(padding: const EdgeInsets.only(left: 10), child: info)))));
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
