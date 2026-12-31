import 'package:matrix/matrix.dart';
import 'package:material_ui/material_ui.dart';

import '../core/call.dart';
import '../core/format.dart';
import '../core/i18n.dart';
import '../core/link_draft.dart';
import '../core/networks.dart';
import '../core/poll.dart';
import '../core/sticker.dart';
import 'avatar.dart';
import 'chats_page.dart' show filterRooms;

const _voice = 'org.matrix.msc3245.voice';

/// Inhalt zum Weiterleiten. Die Datei wird nicht neu hochgeladen, und was nur
/// zum ursprünglichen Chat gehört, etwa ein Zitat, bleibt weg.
Map<String, Object?> forwardContent(Event e, Room to) => {
      for (final k in const ['msgtype', 'body', 'filename', 'format', 'formatted_body', 'info', 'url', 'file', 'org.matrix.msc1767.audio'])
        k: ?e.content[k],
      // Nimmt das Netzwerk keine Sprachnachrichten an, kommt sie als Tondatei an.
      if (to.canSendType(_voice)) _voice: ?e.content[_voice],
    };

/// Lässt sich das weitergeben? Umfragen, Standorte und Anrufe gehören zu ihrem Chat.
bool canForward(Event shown) =>
    !shown.redacted &&
    shown.status.isSent &&
    Poll.of(shown) == null &&
    (shown.hasAttachment || forwardsText(shown));

bool forwardsText(Event e) =>
    e.type == EventTypes.Message &&
    !e.hasAttachment &&
    e.text.isNotEmpty &&
    lostMedia(e) == null &&
    Call.of(e) == null &&
    const {MessageTypes.Text, MessageTypes.Notice, MessageTypes.Emote}.contains(e.messageType);

/// Reiner Text ohne Erwähnungen, die gälten nur im alten Chat.
Future<void> forwardTo(Event shown, Room to) async {
  if (forwardsText(shown)) {
    final text = shown.plaintextBody;
    await to.sendEvent({'msgtype': MessageTypes.Text, 'body': text, previewKey: ?keptPreviews(shown.content, text)});
    return;
  }
  final content = forwardContent(shown, to);
  await (shown.type == EventTypes.Sticker ? sendStickerContent(to, content) : to.sendEvent(content));
}

/// Auswahl der Chats, an die etwas weitergeleitet oder geteilt wird.
class ForwardPage extends StatefulWidget {
  const ForwardPage({super.key, required this.client, required this.types, this.hint, this.next = false});
  final Client client;

  /// Arten der Nachrichten, etwa m.image. Chats ohne diese Möglichkeit fehlen.
  final Set<String> types;
  final String? hint;

  /// Vor dem Senden folgt noch ein Schritt.
  final bool next;
  @override
  State<ForwardPage> createState() => _ForwardPageState();
}

class _ForwardPageState extends State<ForwardPage> {
  String _query = '';
  final _chosen = <Room>{};

  @override
  Widget build(BuildContext context) {
    final rooms = [
      for (final r in filterRooms(widget.client.rooms, query: _query))
        if (r.canSendDefaultMessages && widget.types.every(r.canSendType)) r,
    ];
    return Scaffold(
      appBar: AppBar(
          titleSpacing: 0,
          title: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(border: InputBorder.none, hintText: widget.hint ?? tr('Forward to …')))),
      body: rooms.isEmpty
          ? Center(child: Text(tr('No matching chats.')))
          : ListView.builder(
              padding: const EdgeInsets.only(bottom: 96),
              itemCount: rooms.length,
              itemBuilder: (_, i) {
                final r = rooms[i];
                return CheckboxListTile(
                    value: _chosen.contains(r),
                    onChanged: (v) => setState(() => v! ? _chosen.add(r) : _chosen.remove(r)),
                    secondary: A11Avatar(client: widget.client, name: r.title, uri: r.avatar, network: r.network, size: 42),
                    title: Text(r.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: switch (r.networkName) { final n? => Text(n), null => null });
              }),
      floatingActionButton: _chosen.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: () => Navigator.pop(context, _chosen.toList()),
              icon: Icon(widget.next ? Icons.arrow_forward : Icons.send_rounded),
              label: Text(widget.next ? tr('Next') : tr('Send to {0}', [_chosen.length]))),
    );
  }
}
