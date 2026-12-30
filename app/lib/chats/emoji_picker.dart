import 'dart:math' as math;

import 'package:matrix/matrix.dart' show Room;
import 'package:material_ui/material_ui.dart';

import '../core/emojis.dart';
import '../core/i18n.dart';
import '../core/networks.dart';
import '../sheet.dart';

/// Lässt ein Emoji für eine Reaktion in [room] auswählen. Mit [background] ist die Auswahl dunkel,
/// egal welches Theme gewählt ist.
Future<String?> pickReaction(BuildContext context, Room room, {Color? background}) async {
  final recent = RecentEmojis.of[room.client];
  final allowed = room.allowedReactions;
  final pick = await showSheet<String>(context,
      isScrollControlled: true,
      backgroundColor: background,
      builder: (c) {
        final sheet = _EmojiSheet(recent: recent?.all ?? const [], allowed: allowed, background: background);
        if (background == null) return sheet;
        final scheme = ColorScheme.fromSeed(seedColor: Theme.of(c).colorScheme.primary, brightness: Brightness.dark);
        final text = Theme.of(c).textTheme.bodyMedium;
        return Theme(
            data: ThemeData(
                colorScheme: scheme,
                fontFamily: text?.fontFamily,
                fontFamilyFallback: text?.fontFamilyFallback,
                inputDecorationTheme: Theme.of(c).inputDecorationTheme),
            child: sheet);
      });
  if (pick != null && allowed == null) recent?.add(pick);
  return pick;
}

typedef _Section = ({IconData icon, String title, List<Emoji> emojis});

const _icons = {
  'Smileys & Emotion': Icons.emoji_emotions_outlined,
  'People & Body': Icons.emoji_people,
  'Animals & Nature': Icons.pets,
  'Food & Drink': Icons.restaurant,
  'Travel & Places': Icons.directions_car_outlined,
  'Activities': Icons.sports_soccer,
  'Objects': Icons.lightbulb_outline,
  'Symbols': Icons.emoji_symbols,
  'Flags': Icons.flag_outlined,
};

class _EmojiSheet extends StatefulWidget {
  const _EmojiSheet({required this.recent, required this.allowed, this.background});
  final List<String> recent;

  /// Erlaubt der Chat nur bestimmte, stehen sie ohne Gruppen da.
  final List<String>? allowed;
  final Color? background;
  @override
  State<_EmojiSheet> createState() => _EmojiSheetState();
}

class _EmojiSheetState extends State<_EmojiSheet> {
  static const _cell = 48.0;
  final _query = TextEditingController();
  late final _allowed = {for (final a in widget.allowed ?? const <String>[]) plainEmoji(a)};
  late final List<_Section> _sections = widget.allowed != null
      ? [(icon: Icons.emoji_emotions_outlined, title: '', emojis: [for (final a in widget.allowed!) Emoji(emojiOf(a).text)])]
      : [
          if (widget.recent.isNotEmpty)
            (icon: Icons.schedule, title: tr('Recently used'), emojis: [for (final r in widget.recent) emojiOf(r)]),
          for (final MapEntry(:key, :value) in emojis.entries)
            (icon: _icons[key] ?? Icons.emoji_symbols, title: tr(key), emojis: value),
        ];

  /// Null, solange nichts gesucht wird.
  List<Emoji>? _found;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _search(String q) {
    final scroll = PrimaryScrollController.of(context);
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(() => _found = q.trim().isEmpty
        ? null
        : [
            for (final e in searchEmojis(q))
              if (widget.allowed == null) e else if (_allowed.contains(plainEmoji(e.text))) Emoji(e.text),
          ]);
  }

  Future<void> _tones(Emoji e) async {
    final pick = await showSheet<String>(context,
        backgroundColor: widget.background,
        builder: (c) => SafeArea(
            child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: Wrap(alignment: WrapAlignment.center, children: [
                  for (final text in {plainEmoji(e.tones.first).replaceAll(String.fromCharCode(0x1F3FB), ''), ...e.tones})
                    SizedBox.square(dimension: _cell, child: _button(Emoji(emojiOf(text).text), (t) => Navigator.pop(c, t))),
                ]))));
    if (pick != null && mounted) Navigator.pop(context, pick);
  }

  Widget _button(Emoji e, void Function(String) onPick) {
    final toned = e.tones.isNotEmpty;
    return Tooltip(
        message: tr('React with {0}', [e.text]),
        // Langes Drücken gehört hier den Hauttönen.
        triggerMode: toned ? TooltipTriggerMode.manual : null,
        child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => onPick(e.text),
            onLongPress: toned ? () => _tones(e) : null,
            onSecondaryTap: toned ? () => _tones(e) : null,
            child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Text(e.text, style: const TextStyle(fontSize: 28))))));
  }

  Widget _grid(List<Emoji> list, int columns) => SliverGrid.builder(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: columns, mainAxisExtent: _cell),
      itemCount: list.length,
      itemBuilder: (_, i) => _button(list[i], (text) => Navigator.pop(context, text)));

  /// Springt zu einer Gruppe. Markiert ist die, die oben zu sehen ist.
  Widget _bar(List<double> starts) {
    final scroll = PrimaryScrollController.of(context);
    final s = Theme.of(context).colorScheme;
    return ListenableBuilder(
        listenable: scroll,
        builder: (_, _) {
          final at = scroll.hasClients && scroll.position.hasPixels ? scroll.offset : 0.0;
          final current = _found != null ? -1 : math.max(0, starts.lastIndexWhere((x) => x <= at + 1));
          return Row(children: [
            for (final (i, x) in _sections.indexed)
              Expanded(
                  child: IconButton(
                      tooltip: x.title,
                      isSelected: i == current,
                      padding: EdgeInsets.zero,
                      color: i == current ? s.primary : s.onSurfaceVariant,
                      onPressed: () {
                        if (_found != null) {
                          _query.clear();
                          setState(() => _found = null);
                        }
                        // Nach einer Suche ist die Liste erst mit dem nächsten Bild wieder ganz da.
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted && scroll.hasClients) {
                            scroll.jumpTo(math.min(starts[i], scroll.position.maxScrollExtent));
                          }
                        });
                      },
                      icon: Icon(x.icon, size: 22))),
          ]);
        });
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final media = MediaQuery.of(context);
    final header = media.textScaler.scale(20) + 16;
    final keyboard = media.viewInsets.bottom;
    // Mit offener Tastatur bleibt der obere Rand unter der Statusleiste.
    final height = math.min(420.0, media.size.height - keyboard - media.viewPadding.top - 40);
    return Padding(
        padding: EdgeInsets.only(bottom: keyboard),
        child: SafeArea(
            top: false,
            child: SizedBox(
                height: math.max(0, height),
                child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: LayoutBuilder(builder: (context, box) {
                      final columns = math.max(1, box.maxWidth ~/ _cell);
                      final starts = <double>[];
                      var y = 0.0;
                      for (final x in _sections) {
                        starts.add(y);
                        y += header + (x.emojis.length / columns).ceil() * _cell;
                      }
                      final found = _found;
                      return Column(children: [
                        TextField(
                            controller: _query,
                            onChanged: _search,
                            cursorColor: t.colorScheme.primary,
                            textInputAction: TextInputAction.search,
                            decoration: InputDecoration(
                                isDense: true, prefixIcon: const Icon(Icons.search), hintText: tr('Search emojis'))),
                        if (_sections.length > 1) _bar(starts) else const SizedBox(height: 8),
                        Expanded(
                            child: found != null && found.isEmpty
                                ? Center(child: Text(tr('No emoji found.')))
                                : CustomScrollView(slivers: [
                                    if (found != null)
                                      _grid(found, columns)
                                    else
                                      for (final x in _sections) ...[
                                        if (x.title.isNotEmpty)
                                          SliverToBoxAdapter(
                                              child: Container(
                                                  height: header,
                                                  alignment: AlignmentDirectional.centerStart,
                                                  padding: const EdgeInsets.symmetric(horizontal: 8),
                                                  child: Semantics(
                                                      header: true,
                                                      child: Text(x.title,
                                                          maxLines: 1,
                                                          overflow: TextOverflow.ellipsis,
                                                          style: t.textTheme.titleSmall)))),
                                        _grid(x.emojis, columns),
                                      ],
                                  ])),
                      ]);
                    })))));
  }
}
