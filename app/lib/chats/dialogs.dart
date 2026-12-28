import 'package:material_ui/material_ui.dart';
import '../core/i18n.dart';
import '../core/shortcuts.dart';

/// Fragt Tag und Uhrzeit ab. Termine in der Vergangenheit werden abgelehnt.
Future<DateTime?> pickMoment(BuildContext context, [String? title]) async {
  final now = DateTime.now();
  // Vorschlag in einer Stunde, spätabends ist das schon morgen.
  final later = now.add(const Duration(hours: 1));
  final day = await showDatePicker(
      context: context,
      initialDate: later,
      firstDate: now,
      lastDate: now.add(const Duration(days: 360)),
      helpText: title ?? tr('When should the message be sent?'));
  if (day == null || !context.mounted) return null;
  final time = await showTimePicker(
      context: context, initialTime: TimeOfDay.fromDateTime(later), helpText: tr('Time'));
  if (time == null || !context.mounted) return null;
  final at = DateTime(day.year, day.month, day.day, time.hour, time.minute);
  if (at.isAfter(DateTime.now())) return at;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('This time has already passed.'))));
  return null;
}

class PollDialog extends StatefulWidget {
  const PollDialog({super.key, this.most = 12, this.length, this.onlyMultiple = false});

  /// Was das Netzwerk erlaubt: Zahl der Antworten und ihre Länge.
  final int most;
  final int? length;

  /// Manche Netzwerke kennen nur Umfragen mit mehreren Antworten.
  final bool onlyMultiple;
  @override
  State<PollDialog> createState() => _PollDialogState();
}

class _PollDialogState extends State<PollDialog> {
  final _question = TextEditingController();
  final _answers = [TextEditingController(), TextEditingController()];
  late bool _multiple = widget.onlyMultiple;

  @override
  void dispose() {
    _question.dispose();
    for (final a in _answers) {
      a.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final answers = {for (final a in _answers) if (a.text.trim().isNotEmpty) a.text.trim()}.toList();
    final ok = _question.text.trim().isNotEmpty && answers.length > 1;
    return AlertDialog(
      title: Text(tr('Create a poll')),
      scrollable: true,
      content: SizedBox(
          width: 400,
          child: Column(mainAxisSize: MainAxisSize.min, spacing: 12, children: [
            TextField(
                controller: _question,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(labelText: tr('Question'))),
            for (final (i, a) in _answers.indexed)
              TextField(
                  controller: a,
                  maxLength: widget.length,
                  onChanged: (_) => setState(() {
                        if (i == _answers.length - 1 && a.text.isNotEmpty && _answers.length < widget.most) {
                          _answers.add(TextEditingController());
                        }
                      }),
                  decoration: InputDecoration(labelText: tr('Answer {0}', [i + 1]))),
            if (!widget.onlyMultiple) SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(tr('Allow multiple answers')),
                value: _multiple,
                onChanged: (v) => setState(() => _multiple = v)),
          ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancel'))),
        TextButton(
            onPressed: ok
                ? () => Navigator.pop(context, (question: _question.text.trim(), answers: answers, multiple: _multiple))
                : null,
            child: Text(tr('Send'))),
      ],
    );
  }
}

/// Zeigt einen von der KI erzeugten Text.
Future<void> showText(BuildContext context, String title, String text) => showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
          title: Text(title),
          scrollable: true,
          content: SelectableText(text),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: Text(tr('Close')))],
        ));

/// Übersicht der Tastenkürzel.
Future<void> showShortcuts(BuildContext context) => showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
          title: Text(tr('Keyboard shortcuts')),
          scrollable: true,
          content: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
            for (final (keys, what) in shortcutHelp)
              MergeSemantics(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(keys, style: Theme.of(c).textTheme.labelLarge),
                Text(what),
              ])),
          ]),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: Text(tr('Close')))],
        ));
