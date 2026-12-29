import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'core/device.dart';
import 'core/i18n.dart';
import 'core/updates.dart';
import 'core/web_version.dart';
import 'parts.dart';

/// Installierte Version, neue Version mit Neuerungen und der Knopf zum Aktualisieren.
class UpdatePage extends StatelessWidget {
  const UpdatePage({super.key, this.updates});
  final Updates? updates;

  @override
  Widget build(BuildContext context) {
    final u = updates ?? Updates.instance;
    return ListenableBuilder(listenable: u, builder: (context, _) => _page(context, u));
  }

  Widget _page(BuildContext context, Updates u) {
    final t = Theme.of(context);
    final quiet = t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant);
    final r = u.available;
    final idle = u.phase == UpdatePhase.idle;
    final checked = u.checked;
    return Scaffold(
      appBar: AppBar(title: Text(tr('App update'))),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(padding: const EdgeInsets.only(bottom: 32), children: [
            Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                      r != null
                          ? tr('Version {0} is available', [r.version])
                          : checked != null
                              ? tr('A11Chats is up to date')
                              : tr('Version {0}', [u.installed ?? '…']),
                      style: t.textTheme.titleLargeStrong),
                  const SizedBox(height: 4),
                  if (r != null || checked != null) Text(tr('Installed: {0}', [u.installed ?? '…']), style: quiet),
                  if (checked != null)
                    Text(tr('Last checked: {0}', [DateFormat.yMMMd(language).add_Hm().format(checked)]), style: quiet),
                  if (r != null && r.notes.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Text(tr('What\'s new'), style: t.textTheme.titleMediumStrong),
                    const SizedBox(height: 4),
                    Text(r.notes, style: t.textTheme.bodyLarge),
                  ],
                  if (u.problem != null) ...[
                    const SizedBox(height: 16),
                    Semantics(liveRegion: true, child: Text(u.problem!, style: TextStyle(color: t.colorScheme.error))),
                  ],
                  const SizedBox(height: 20),
                  if (u.phase == UpdatePhase.downloading || u.phase == UpdatePhase.installing) ...[
                    Text(u.phase == UpdatePhase.installing
                        ? tr('Installing …')
                        : tr('Downloading: {0} %', [(u.progress * 100).floor()])),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                        value: u.phase == UpdatePhase.installing ? null : u.progress, borderRadius: BorderRadius.circular(2)),
                  ] else if (r != null)
                    FilledButton(
                        onPressed: idle ? u.install : null,
                        child: Text(tr('Update ({0} MB)', [(r.size / 1000000).ceil()])))
                  else
                    FilledButton.tonal(
                        onPressed: idle && u.installed != null ? u.check : null,
                        child: Text(u.phase == UpdatePhase.checking ? tr('Checking …') : tr('Check for updates'))),
                  if (r != null) ...[
                    const SizedBox(height: 12),
                    Text(tr('A11Chats closes for the update, open it again afterwards. The first time, Android may ask whether A11Chats is allowed to install apps.'),
                        style: quiet),
                  ],
                ])),
            const Divider(height: 1),
            SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                title: Text(tr('Check automatically')),
                subtitle: Text(tr('Asks GitHub for new versions. Nothing about you or your chats is sent.')),
                value: u.automatic,
                onChanged: u.setAutomatic),
          ]),
        ),
      ),
    );
  }
}

/// Hinweis über der Chatliste, sobald es eine neue Version gibt.
class UpdateLine extends StatelessWidget {
  const UpdateLine({super.key, this.updates});
  final Updates? updates;

  @override
  Widget build(BuildContext context) {
    final u = updates ?? Updates.instance;
    return ListenableBuilder(
        listenable: u,
        builder: (context, _) {
          if (u.hidden) return const SizedBox();
          return ListTile(
              dense: true,
              leading: const Icon(Icons.system_update_outlined),
              title: Text(tr('Version {0} is available', [u.available!.version])),
              trailing: IconButton(tooltip: tr('Hide'), icon: const Icon(Icons.close), onPressed: u.hide),
              onTap: () => Navigator.of(context)
                  .push(MaterialPageRoute<void>(builder: (_) => UpdatePage(updates: updates))));
        });
  }
}

/// Lädt die Web-App neu, aber nicht, solange noch etwas verschickt wird.
void reloadWeb(BuildContext context, {required bool sending}) => sending
    ? ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(tr('Something is still being sent. Please try again in a moment.'))))
    : Device.instance.reload();

/// Hinweis über der Chatliste, sobald der Server eine andere Version der Web-App hat als dieser Tab.
class ReloadLine extends StatelessWidget {
  const ReloadLine({super.key, required this.sending, this.version});
  final bool Function() sending;
  final WebVersion? version;

  @override
  Widget build(BuildContext context) {
    final v = version ?? WebVersion.instance;
    return ListenableBuilder(
        listenable: v,
        builder: (context, _) => v.available == null
            ? const SizedBox()
            : ListTile(
                dense: true,
                leading: const Icon(Icons.system_update_outlined),
                title: Text(tr('Version {0} is available', [v.available!])),
                trailing: TextButton(
                    onPressed: () => reloadWeb(context, sending: sending()), child: Text(tr('Reload')))));
  }
}
