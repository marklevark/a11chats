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

/// The time, with the day if it is not the one of the message. "by" means it may have been earlier.
String readTime(Event e, ({DateTime time, bool exact}) at) {
  final text = dayOf(at.time) == dayOf(e.originServerTs) ? clock(at.time) : '${dayLabel(at.time)}, ${clock(at.time)}';
  return at.exact ? text : tr('by {0}', [text]);
}

/// Everyone who has read exactly this far, and when. With only one other person the picture would say nothing.
class ReaderRow extends StatelessWidget {
  const ReaderRow(this.event, this.readers, this.receipts, {super.key, required this.onTap});
  final Event event;
  final List<String> readers;
  final ReadReceipts receipts;
  final VoidCallback? onTap;
  static const _most = 4;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context), room = event.room, more = readers.length - _most;
    final style = t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant);
    String? time(String id) => switch (receipts.readAt(event, id)) { final at? => readTime(event, at), _ => null };
    final names = [for (final id in readers) '${_user(room, id).calcDisplayname()} ${time(id) ?? ''}'.trim()].join(', ');
    return Semantics(
        button: true,
        label: '${tr('Read by')}: $names',
        excludeSemantics: true,
        child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(10),
            child: Padding(
                padding: const EdgeInsets.fromLTRB(6, 3, 2, 3),
                child: room.isGroup
                    ? Wrap(alignment: WrapAlignment.end, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 3, children: [
                        for (final id in readers.take(_most))
                          Row(mainAxisSize: MainAxisSize.min, spacing: 3, children: [
                            A11Avatar(client: room.client, name: _user(room, id).calcDisplayname(), uri: _user(room, id).avatarUrl, size: 16),
                            if (time(id) case final at?) Text(at, style: style),
                          ]),
                        if (more > 0) Text('+$more', style: style),
                      ])
                    : Text(switch (time(readers.first)) { final at? => tr('Read {0}', [at]), _ => tr('read') }, style: style))));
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
                  subtitle: at == null ? null : Text(readTime(event, at)));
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
