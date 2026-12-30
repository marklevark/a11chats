import 'dart:async';

import 'package:matrix/matrix.dart';
import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/i18n.dart';
import '../sheet.dart';

/// Die Nachricht, auf die [e] antwortet. Null, wenn es keine gibt oder sie sich nicht laden lässt.
Future<Event?> answeredBy(Event e, Timeline? timeline) async {
  final id = e.inReplyToEventId();
  if (id == null) return null;
  try {
    return await (timeline?.getEventById(id) ?? e.room.getEventById(id)).timeout(const Duration(seconds: 5));
  } catch (error) {
    Logs().w('Quoted message could not be loaded', error);
    return null;
  }
}

/// Worauf [e] antwortet, worauf das wiederum antwortet und so weiter, älteste zuerst und ohne [e].
/// [whole] ist falsch, wenn sich der Anfang nicht laden ließ.
Future<({List<Event> events, bool whole})> replyChain(Event e, Timeline? timeline) async {
  final chain = <Event>[];
  // Eine fehlerhafte Bridge könnte Nachrichten im Kreis aufeinander antworten lassen.
  final seen = {'${e.eventId}'};
  var last = e;
  while (chain.length < 100) {
    final id = last.inReplyToEventId();
    if (id == null || !seen.add('$id')) break;
    final next = await answeredBy(last, timeline);
    if (next == null) return (events: chain.reversed.toList(), whole: false);
    chain.add(last = next);
  }
  return (events: chain.reversed.toList(), whole: true);
}

/// Eine Nachricht in einer Zeile, davor der Name.
class QuoteLine extends StatelessWidget {
  const QuoteLine(this.event, {super.key, this.timeline, this.style});
  final Event event;
  final Timeline? timeline;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final t = timeline;
    final name = event.senderId == event.room.client.userID
        ? tr('You: ')
        : '${event.senderFromMemoryOrFallback.calcDisplayname()}: ';
    return Text.rich(
        TextSpan(children: [
          TextSpan(text: name, style: const TextStyle(fontWeight: FontWeight.w600)),
          TextSpan(text: preview(t == null ? event : event.getDisplayEvent(t)).replaceAll('\n', ' ')),
        ]),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style);
  }
}

/// Was vor der Nachricht kam, auf die gerade geantwortet wird. Ohne Vorgeschichte ist hier nichts.
class ReplyHistory extends StatefulWidget {
  const ReplyHistory(this.event, {super.key, this.timeline});
  final Event event;
  final Timeline? timeline;
  @override
  State<ReplyHistory> createState() => _ReplyHistoryState();
}

class _ReplyHistoryState extends State<ReplyHistory> {
  List<Event> _chain = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ReplyHistory old) {
    super.didUpdateWidget(old);
    if (old.event.eventId == widget.event.eventId) return;
    _chain = const [];
    _load();
  }

  Future<void> _load() async {
    final e = widget.event, chain = (await replyChain(e, widget.timeline)).events;
    if (mounted && e.eventId == widget.event.eventId) setState(() => _chain = chain);
  }

  @override
  Widget build(BuildContext context) {
    if (_chain.isEmpty) return const SizedBox(width: double.infinity);
    final t = Theme.of(context), s = t.colorScheme;
    // Die angeschnittene vierte Zeile zeigt, dass es weitergeht. Im Querformat ist neben der Tastatur kaum Platz.
    final room = MediaQuery.sizeOf(context).height < 500 ? 24.0 : 84.0;
    return Padding(
        padding: const EdgeInsets.only(top: 8, right: 12),
        child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.textScalerOf(context).scale(room)),
            child: SingleChildScrollView(
                primary: false,
                reverse: true,
                child: Container(
                    width: double.infinity,
                    // Die Linie läuft auf das Symbol der Antwort darunter zu.
                    margin: const EdgeInsets.only(left: 9),
                    padding: const EdgeInsets.only(left: 19),
                    decoration: BoxDecoration(border: Border(left: BorderSide(color: s.outlineVariant, width: 2))),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      for (final e in _chain)
                        Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: QuoteLine(e,
                                timeline: widget.timeline,
                                style: t.textTheme.bodySmall?.copyWith(color: s.onSurfaceVariant))),
                    ])))));
  }
}

/// Zeigt die Antwortkette von [from] und springt darin zur zitierten Nachricht [quoted].
/// Liefert die Nachricht, die im Verlauf gezeigt werden soll.
Future<Event?> showReplyChain(BuildContext context,
        {required Event from,
        required Event quoted,
        required Timeline timeline,
        required Color background,
        required Widget Function(Event) bubble}) =>
    showSheet<Event>(context,
        isScrollControlled: true,
        backgroundColor: background,
        builder: (c) => ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(c).height * 0.8),
            child: _Chain(from: from, quoted: quoted, timeline: timeline, bubble: bubble)));

class _Chain extends StatefulWidget {
  const _Chain({required this.from, required this.quoted, required this.timeline, required this.bubble});
  final Event from, quoted;
  final Timeline timeline;
  final Widget Function(Event) bubble;
  @override
  State<_Chain> createState() => _ChainState();
}

class _ChainState extends State<_Chain> {
  final _target = GlobalKey();
  late List<Event> _events = [widget.quoted, widget.from];
  bool _loading = true, _whole = true, _lit = true;
  Timer? _dim;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _dim?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final (:events, :whole) = await replyChain(widget.quoted, widget.timeline);
    if (!mounted) return;
    setState(() {
      _events = [...events, widget.quoted, widget.from];
      _whole = whole;
      _loading = false;
    });
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    if (_target.currentContext case final c? when c.mounted) await Scrollable.ensureVisible(c, alignment: 0.5);
    if (mounted) _dim = Timer(const Duration(milliseconds: 1500), () => setState(() => _lit = false));
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context), s = t.colorScheme;
    final small = t.textTheme.labelMedium?.copyWith(color: s.onSurfaceVariant);
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Semantics(header: true, child: Text(tr('Reply chain'), style: t.textTheme.titleMedium))),
      if (_loading) const LinearProgressIndicator(minHeight: 3),
      Flexible(
          child: SingleChildScrollView(
              child: SafeArea(
                  top: false,
                  minimum: const EdgeInsets.only(bottom: 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (!_whole)
                      Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                          child: Text(tr('The beginning couldn\'t be loaded.'), textAlign: TextAlign.center, style: small)),
                    for (final (i, e) in _events.indexed) ...[
                      if (i == 0 || dayOf(_events[i - 1].originServerTs) != dayOf(e.originServerTs))
                        Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(dayLabel(e.originServerTs), textAlign: TextAlign.center, style: small)),
                      ColoredBox(
                          key: identical(e, widget.quoted) ? _target : null,
                          color: _lit && identical(e, widget.quoted)
                              ? s.primary.withValues(alpha: 0.18)
                              : Colors.transparent,
                          child: Semantics(
                              button: true,
                              onTapHint: tr('go to this message'),
                              child: InkWell(
                                  onTap: () => Navigator.pop(context, e),
                                  child: Padding(
                                      padding: const EdgeInsets.only(bottom: 4),
                                      child: AbsorbPointer(child: widget.bubble(e)))))),
                    ],
                  ])))),
    ]);
  }
}
