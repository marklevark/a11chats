import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'api.dart';
import 'core/device.dart';
import 'networks_page.dart';

/// Führt durch die Schritte, die die Bridge für ein Netzwerk vorgibt.
class ConnectPage extends StatefulWidget {
  const ConnectPage({super.key, required this.api, required this.network});
  final Api api;
  final Network network;
  @override
  State<ConnectPage> createState() => _ConnectPageState();
}

class _ConnectPageState extends State<ConnectPage> {
  LoginStep? _step;
  String? _error;
  bool _busy = true;
  bool _finished = false;
  Map<String, TextEditingController> _inputs = {};

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    final s = _step;
    if (s != null && !_finished && s.loginId.isNotEmpty) {
      widget.api.cancel(widget.network.id, s).ignore();
    }
    for (final c in _inputs.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _start() => _run(() async {
        final available = await widget.api.flows(widget.network.id);
        final flow = widget.network.preferred.where(available.contains).firstOrNull;
        if (flow == null) throw ApiException('Dieses Netzwerk lässt sich hier zurzeit nicht verbinden.');
        return widget.api.start(widget.network.id, flow);
      });

  Future<void> _run(Future<LoginStep> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final next = await action();
      if (!mounted) return;
      if (next.isComplete) {
        _finished = true;
        Navigator.of(context).pop(true);
        return;
      }
      for (final c in _inputs.values) {
        c.dispose();
      }
      setState(() {
        _step = next;
        _busy = false;
        _inputs = {
          if (next.type == 'user_input')
            for (final f in next.fields) f.id: TextEditingController(text: f.options.firstOrNull)
        };
      });
      // Codes werden angezeigt, während die Bridge auf die Bestätigung wartet.
      if (next.type == 'display_and_wait') {
        unawaited(_run(() => widget.api.submit(widget.network.id, next)));
      } else if (next.type == 'cookies' && Device.android) {
        unawaited(_run(() async {
          final values = await Device.instance.webLogin(next.params);
          if (values == null) throw ApiException('Die Anmeldung wurde abgebrochen.');
          return widget.api.submit(widget.network.id, next, values);
        }));
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
        _finished = true;
      });
    }
  }

  void _submit() =>
      _run(() => widget.api.submit(widget.network.id, _step!, {for (final e in _inputs.entries) e.key: e.value.text.trim()}));

  void _retry() {
    setState(() {
      _step = null;
      _finished = false;
    });
    _start();
  }

  static String _label(LoginField f) => switch (f.type) {
        'phone_number' => 'Telefonnummer',
        'email' => 'E-Mail-Adresse',
        'username' => 'Benutzername oder E-Mail',
        'password' => 'Passwort',
        '2fa_code' => 'Bestätigungscode',
        _ => f.name,
      };

  Widget _display(LoginStep s, ThemeData t) => switch (s.displayType) {
        'qr' => Center(
            child: Container(
                color: Colors.white,
                padding: const EdgeInsets.all(16),
                child: QrImageView(data: s.displayData, size: 260, semanticsLabel: 'QR-Code zum Verbinden'))),
        'code' || 'emoji' => Column(children: [
            SelectableText(s.displayData,
                textAlign: TextAlign.center,
                style: t.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w600, letterSpacing: 2)),
            if (s.displayType == 'code')
              TextButton.icon(
                  onPressed: () => Clipboard.setData(ClipboardData(text: s.displayData)),
                  icon: const Icon(Icons.copy_outlined),
                  label: const Text('Code kopieren')),
          ]),
        _ => const Center(child: CircularProgressIndicator()),
      };

  List<Widget> _content(ThemeData t) {
    final s = _step;
    if (_error != null) {
      return [
        Semantics(liveRegion: true, child: Text(_error!, style: t.textTheme.bodyLarge)),
        const SizedBox(height: 24),
        FilledButton(onPressed: _retry, child: const Text('Neu versuchen')),
      ];
    }
    if (s == null) return const [Center(child: CircularProgressIndicator())];
    return switch (s.type) {
      'user_input' => [
          // Bekannte Felder erklären sich selbst, sonst den Hinweis der Bridge zeigen.
          if (s.instructions.isNotEmpty && s.fields.any((f) => _label(f) == f.name)) ...[
            Text(s.instructions),
            const SizedBox(height: 20)
          ],
          for (final f in s.fields) ...[
            if (f.options.isNotEmpty)
              DropdownMenu<String>(
                  controller: _inputs[f.id],
                  label: Text(f.name),
                  expandedInsets: EdgeInsets.zero,
                  dropdownMenuEntries: [for (final o in f.options) DropdownMenuEntry(value: o, label: o)])
            else
              TextField(
                  controller: _inputs[f.id],
                  obscureText: f.secret,
                  autocorrect: false,
                  keyboardType: switch (f.type) {
                    'phone_number' => TextInputType.phone,
                    'email' => TextInputType.emailAddress,
                    _ => TextInputType.text,
                  },
                  onSubmitted: (_) => _busy ? null : _submit(),
                  decoration: InputDecoration(
                      labelText: _label(f),
                      helperText: f.type == 'phone_number' ? 'Mit Ländervorwahl, zum Beispiel +49' : null)),
            const SizedBox(height: 16),
          ],
          FilledButton(onPressed: _busy ? null : _submit, child: Text(_busy ? 'Bitte warten …' : 'Weiter')),
        ],
      'display_and_wait' => [
          Text(
              s.displayType == 'code'
                  ? 'Öffne die Benachrichtigung von ${widget.network.name} und gib dort diesen Code ein.'
                  : s.displayType == 'qr'
                      ? widget.network.hint
                      : s.instructions,
              style: t.textTheme.bodyLarge),
          const SizedBox(height: 24),
          _display(s, t),
          const SizedBox(height: 24),
          Text('Warte auf Bestätigung …', textAlign: TextAlign.center, style: t.textTheme.bodyMedium),
        ],
      'cookies' when Device.android => const [Center(child: CircularProgressIndicator())],
      'cookies' => [
          Text('${widget.network.name} lässt sich nur in der Android-App verbinden. Danach erscheinen die Chats auch hier.',
              style: t.textTheme.bodyLarge)
        ],
      _ => [Text('Diese Anmeldung wird in dieser Version noch nicht unterstützt.', style: t.textTheme.bodyLarge)],
    };
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text('${widget.network.name} verbinden')),
      body: Align(
        alignment: Alignment.topCenter,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _content(t))),
        ),
      ),
    );
  }
}
