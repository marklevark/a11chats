import 'package:matrix/matrix.dart' show Logs;
import 'package:material_ui/material_ui.dart';

import 'core/account.dart';
import 'core/i18n.dart';

/// Eigene Textbausteine anlegen, ändern und löschen.
class SnippetsPage extends StatefulWidget {
  const SnippetsPage({super.key, required this.account});
  final AccountService account;
  @override
  State<SnippetsPage> createState() => _SnippetsPageState();
}

class _SnippetsPageState extends State<SnippetsPage> {
  late final _store = widget.account.store;
  bool _busy = false;

  Future<void> _save(String? old, String? text) async {
    setState(() => _busy = true);
    try {
      await _store.setSnippet(old, text);
    } catch (e, s) {
      Logs().e('Snippet could not be saved', e, s);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('That didn\'t work. Please try again.'))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit([String? old]) async {
    final text = await showDialog<String>(context: context, builder: (_) => _SnippetDialog(old));
    if (text != null && text.isNotEmpty && text != old) await _save(old, text);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(
          title: Text(tr('Text snippets')),
          bottom: _busy
              ? const PreferredSize(preferredSize: Size.fromHeight(3), child: LinearProgressIndicator(minHeight: 3))
              : null),
      body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListenableBuilder(
                  listenable: _store,
                  builder: (context, _) => ListView(padding: const EdgeInsets.only(bottom: 32), children: [
                        Padding(
                            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                            child: Text(tr('Texts you write often. In a chat, type / at the beginning to insert one.'))),
                        for (final s in _store.snippets)
                          ListTile(
                              title: Text(s, maxLines: 3, overflow: TextOverflow.ellipsis),
                              onTap: _busy ? null : () => _edit(s),
                              trailing: IconButton(
                                  tooltip: tr('Delete snippet'),
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: _busy ? null : () => _save(s, null))),
                        ListTile(
                            leading: const Icon(Icons.add),
                            title: Text(tr('Add snippet')),
                            onTap: _busy ? null : _edit),
                      ])))));
}

class _SnippetDialog extends StatefulWidget {
  const _SnippetDialog(this.text);
  final String? text;
  @override
  State<_SnippetDialog> createState() => _SnippetDialogState();
}

class _SnippetDialogState extends State<_SnippetDialog> {
  late final _input = TextEditingController(text: widget.text);

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
          title: Text(widget.text == null ? tr('New snippet') : tr('Edit snippet')),
          content: TextField(controller: _input, autofocus: true, minLines: 2, maxLines: 8),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancel'))),
            TextButton(onPressed: () => Navigator.pop(context, _input.text.trim()), child: Text(tr('Save'))),
          ]);
}
