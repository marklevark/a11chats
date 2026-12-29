import 'package:material_ui/material_ui.dart';

import 'core/i18n.dart';
import 'core/server_update.dart';
import 'parts.dart';

/// Version des Servers, neue Version mit Neuerungen und der Knopf zum Aktualisieren.
class ServerUpdatePage extends StatelessWidget {
  const ServerUpdatePage(this.update, {super.key});
  final ServerUpdate update;

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: update, builder: (context, _) => _page(context, update));

  Widget _page(BuildContext context, ServerUpdate u) {
    final t = Theme.of(context);
    final quiet = t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant);
    final next = u.available;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Server update'))),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
            Text(
                next != null ? tr('Version {0} is available', [next]) : tr('Version {0}', [u.installed ?? '…']),
                style: t.textTheme.titleLargeStrong),
            const SizedBox(height: 4),
            if (next != null) Text(tr('Installed: {0}', [u.installed ?? '…']), style: quiet),
            if (next == null && u.finished) Text(tr('The server was updated.'), style: quiet),
            if (next != null && u.notes.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text(tr('What\'s new'), style: t.textTheme.titleMediumStrong),
              const SizedBox(height: 4),
              Text(u.notes, style: t.textTheme.bodyLarge),
            ],
            if (u.problem case final p?) ...[
              const SizedBox(height: 16),
              Semantics(liveRegion: true, child: Text(p, style: TextStyle(color: t.colorScheme.error))),
            ],
            const SizedBox(height: 20),
            if (u.running) ...[
              Semantics(liveRegion: true, child: Text(u.step)),
              const SizedBox(height: 8),
              LinearProgressIndicator(borderRadius: BorderRadius.circular(2)),
              const SizedBox(height: 12),
              Text(tr('You can close A11Chats, the server continues on its own.'), style: quiet),
            ] else if (next != null) ...[
              Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton(onPressed: u.checking ? null : u.start, child: Text(tr('Update server')))),
              const SizedBox(height: 12),
              Text(tr('The server makes a backup first and is unavailable for a few minutes. Chats, media and keys are kept. If something goes wrong, it returns to the current version.'),
                  style: quiet),
            ] else
              Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.tonal(
                      onPressed: u.checking ? null : () => u.load(check: true),
                      child: Text(u.checking ? tr('Checking …') : tr('Check for updates')))),
          ]),
        ),
      ),
    );
  }
}

/// Zeile in den Einstellungen. Sie erscheint nur, wenn der Server das Update anbietet.
class ServerUpdateRow extends StatefulWidget {
  const ServerUpdateRow(this.update, {super.key});
  final ServerUpdate update;
  @override
  State<ServerUpdateRow> createState() => _ServerUpdateRowState();
}

class _ServerUpdateRowState extends State<ServerUpdateRow> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.update.load(check: true, quiet: true));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: widget.update,
      builder: (context, _) {
        final u = widget.update;
        if (u.offered != true) return const SizedBox.shrink();
        return ListTile(
            leading: const Icon(Icons.dns_outlined),
            title: Text(tr('Server update')),
            subtitle: Text(u.running
                ? u.step
                : u.available != null
                    ? tr('Version {0} is available', [u.available!])
                    : tr('Version {0}', [u.installed ?? '…'])),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ServerUpdatePage(u))));
      });
}
