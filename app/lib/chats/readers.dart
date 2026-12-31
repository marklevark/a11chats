import 'package:matrix/matrix.dart';
import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/i18n.dart';
import '../core/networks.dart';
import '../parts.dart';
import '../sheet.dart';
import 'avatar.dart';
import 'bubble.dart' show ReadReceipts;

// Who has read a message in a group. Added in this fork.

User _user(Room r, String id) => r.unsafeGetUserFromMemoryOrFallback(UserId(id));

/// Small pictures of everyone who has read exactly this far.
class ReaderRow extends StatelessWidget {
  const ReaderRow(this.room, this.readers, {super.key, required this.onTap});
  final Room room;
  final List<String> readers;
  final VoidCallback? onTap;
  static const _most = 6;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context), more = readers.length - _most;
    final names = [for (final id in readers) _user(room, id).calcDisplayname()].join(', ');
    return Semantics(
        button: true,
        label: '${tr('Read by')}: $names',
        excludeSemantics: true,
        child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(10),
            child: Padding(
                padding: const EdgeInsets.fromLTRB(6, 3, 2, 3),
                child: Row(mainAxisSize: MainAxisSize.min, spacing: 3, children: [
                  for (final id in readers.take(_most))
                    A11Avatar(client: room.client, name: _user(room, id).calcDisplayname(), uri: _user(room, id).avatarUrl, size: 16),
                  if (more > 0) Text('+$more', style: t.textTheme.labelSmall),
                ]))));
  }
}

/// Lists who has read [event] and who has not.
Future<void> showReaders(BuildContext context, Event event, ReadReceipts receipts) {
  final room = event.room;
  // For members the device does not know yet.
  final members = room.requestParticipants([Membership.join], true);
  return showSheet<void>(context,
      isScrollControlled: true,
      builder: (context) => FutureBuilder(
          future: members,
          builder: (context, d) {
            final t = Theme.of(context);
            if (!d.hasData && !d.hasError) return const SizedBox(height: 200, child: Center(child: Busy()));
            final read = receipts.readers(event);
            final open = [
              for (final u in d.data ?? const <User>[])
                if (u.id != room.client.userID && !isAutomatic(u.id) && !read.contains(u.id)) '${u.id}',
            ];
            Widget title(String text) => Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Text(text, style: t.textTheme.titleSmall?.copyWith(color: t.colorScheme.primary)));
            Widget person(String id) {
              final u = _user(room, id), at = receipts.readAt(event, id);
              return ListTile(
                  leading: A11Avatar(client: room.client, name: u.calcDisplayname(), uri: u.avatarUrl, size: 38),
                  title: Text(u.calcDisplayname()),
                  subtitle: at == null ? null : Text('${dayLabel(at)}, ${clock(at)}'));
            }

            return SafeArea(
                child: ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.75),
                    child: ListView(shrinkWrap: true, children: [
                      title(tr('Read by {0}', [read.length])),
                      for (final id in read) person(id),
                      if (open.isNotEmpty) title(tr('No read receipt yet ({0})', [open.length])),
                      for (final id in open) person(id),
                      Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                          child: Text(tr('Anyone who turned off read receipts only shows up here after writing something.'),
                              style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant))),
                    ])));
          }));
}
