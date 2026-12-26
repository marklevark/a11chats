import 'dart:async';

import 'package:matrix/matrix.dart';
import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/networks.dart';
import '../core/search.dart';
import 'avatar.dart';

/// Trefferliste: erst passende Chats, darunter passende Nachrichten.
class SearchView extends StatefulWidget {
  const SearchView(
      {super.key,
      required this.client,
      required this.query,
      required this.chats,
      required this.rooms,
      required this.onOpen});
  final Client client;
  final String query;
  final List<Widget> chats;
  final List<Room> rooms;
  final ValueChanged<Event> onOpen;
  @override
  State<SearchView> createState() => _SearchViewState();
}

class _SearchViewState extends State<SearchView> {
  late final _search = MessageSearch(widget.rooms, widget.query);
  late final Timer _wait;

  @override
  void initState() {
    super.initState();
    // Erst suchen, wenn beim Tippen eine kurze Pause entsteht.
    _wait = Timer(const Duration(milliseconds: 450), () => unawaited(_search.run()));
  }

  @override
  void dispose() {
    _wait.cancel();
    _search.dispose();
    super.dispose();
  }

  /// Ausschnitt rund um den Treffer.
  String _snippet(Event e) {
    final text = e.plaintextBody.replaceAll('\n', ' ');
    final at = text.toLowerCase().indexOf(widget.query.toLowerCase().split(' ').first);
    return at > 40 ? '… ${text.substring(at - 30)}' : text;
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    Widget head(String s) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(s, style: t.textTheme.labelLarge?.copyWith(color: t.colorScheme.primary)));
    return ListenableBuilder(
      listenable: _search,
      builder: (context, _) => ListView(padding: const EdgeInsets.only(bottom: 88), children: [
        if (widget.chats.isNotEmpty) ...[head('Chats'), ...widget.chats],
        head('Nachrichten'),
        for (final e in _search.hits.take(300))
          ListTile(
              leading: A11Avatar(
                  client: widget.client, name: e.room.title, uri: e.room.avatar, network: e.room.network, size: 42),
              title: Text(e.room.title, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(_snippet(e), maxLines: 2, overflow: TextOverflow.ellipsis),
              trailing: Text(listTime(e.originServerTs), style: t.textTheme.bodySmall),
              onTap: () => widget.onOpen(e)),
        if (_search.running)
          Padding(
              padding: const EdgeInsets.all(20),
              child: Row(children: [
                const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                const SizedBox(width: 12),
                Text('${_search.done} von ${widget.rooms.length} Chats durchsucht'),
              ]))
        else if (_search.hits.isEmpty)
          const Padding(padding: EdgeInsets.all(16), child: Text('Keine Nachricht enthält diesen Text.')),
      ]),
    );
  }
}
