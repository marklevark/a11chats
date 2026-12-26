import 'package:material_ui/material_ui.dart';

import 'chats/dialogs.dart';
import 'core/account.dart';
import 'core/format.dart';
import 'core/networks.dart';
import 'core/schedule.dart';

/// Alle Nachrichten, die später hinausgehen.
class PlannedPage extends StatefulWidget {
  const PlannedPage({super.key, required this.account});
  final AccountService account;
  @override
  State<PlannedPage> createState() => _PlannedPageState();
}

class _PlannedPageState extends State<PlannedPage> {
  late Future<List<Planned>> _list = widget.account.client.planned();

  Future<void> _do(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Das hat nicht geklappt. Bitte erneut versuchen.')));
      }
    }
    if (mounted) setState(() => _list = widget.account.client.planned());
  }

  /// Erst die neue Fassung anlegen, dann die alte entfernen: so geht nichts verloren.
  Future<void> _replace(Planned p, {String? text, DateTime? at}) => _do(() async {
        await widget.account.client.plan(p.room!, text ?? p.text, at ?? p.at);
        await widget.account.client.cancelPlanned(p);
      });

  Future<void> _edit(Planned p) async {
    final input = TextEditingController(text: p.text);
    final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
              title: const Text('Nachricht ändern'),
              content: TextField(controller: input, minLines: 2, maxLines: 8, autofocus: true),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Abbrechen')),
                TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Speichern')),
              ],
            ));
    if (ok == true && input.text.trim().isNotEmpty) await _replace(p, text: input.text.trim());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Geplante Nachrichten')),
        body: FutureBuilder(
          future: _list,
          builder: (context, d) {
            if (d.hasError) return const Center(child: Text('Die geplanten Nachrichten konnten nicht geladen werden.'));
            final list = d.data;
            if (list == null) return const Center(child: CircularProgressIndicator());
            if (list.isEmpty) {
              return const Center(
                  child: Padding(
                      padding: EdgeInsets.all(32),
                      child: Text('Nichts geplant. Schreibe eine Nachricht und halte den Senden-Knopf gedrückt.',
                          textAlign: TextAlign.center)));
            }
            return ListView(children: [
              for (final p in list)
                ListTile(
                    title: Text(p.text, maxLines: 3, overflow: TextOverflow.ellipsis),
                    subtitle: Text('${p.room?.title ?? 'Unbekannter Chat'}, ${futureDay(p.at)} um ${clock(p.at)} Uhr'),
                    trailing: PopupMenuButton<Future<void> Function()>(
                        tooltip: 'Mehr',
                        onSelected: (f) => f(),
                        itemBuilder: (_) => [
                              PopupMenuItem(
                                  value: () => _do(() => widget.account.client.sendPlannedNow(p)),
                                  child: const Text('Jetzt senden')),
                              if (p.room != null) ...[
                                PopupMenuItem(value: () => _edit(p), child: const Text('Text ändern')),
                                PopupMenuItem(
                                    value: () async {
                                      final at = await pickMoment(context);
                                      if (at != null) await _replace(p, at: at);
                                    },
                                    child: const Text('Termin ändern')),
                              ],
                              PopupMenuItem(
                                  value: () => _do(() => widget.account.client.cancelPlanned(p)),
                                  child: const Text('Löschen')),
                            ])),
            ]);
          },
        ),
      );
}
