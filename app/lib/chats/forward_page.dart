import 'package:matrix/matrix.dart';
import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../core/networks.dart';
import 'avatar.dart';
import 'chats_page.dart' show filterRooms;

/// Inhalt zum Weiterleiten. Die Datei wird nicht neu hochgeladen, und was nur
/// zum ursprünglichen Chat gehört, etwa ein Zitat, bleibt weg.
Map<String, Object?> forwardContent(Event e) => {
      for (final k in const ['msgtype', 'body', 'filename', 'format', 'formatted_body', 'info', 'url', 'file'])
        k: ?e.content[k],
    };

/// Auswahl der Chats, an die ein Bild weitergeleitet wird.
class ForwardPage extends StatefulWidget {
  const ForwardPage({super.key, required this.client, required this.type});
  final Client client;

  /// Art der Nachricht, etwa m.image. Chats ohne diese Möglichkeit fehlen.
  final String type;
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
        if (r.canSendDefaultMessages && r.canSendType(widget.type)) r,
    ];
    return Scaffold(
      appBar: AppBar(
          titleSpacing: 0,
          title: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(border: InputBorder.none, hintText: tr('Forward to …')))),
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
                    subtitle: switch (r.network) { final n? => Text(n.name), null => null });
              }),
      floatingActionButton: _chosen.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: () => Navigator.pop(context, _chosen.toList()),
              icon: const Icon(Icons.send_rounded),
              label: Text(tr('Send to {0}', [_chosen.length]))),
    );
  }
}
