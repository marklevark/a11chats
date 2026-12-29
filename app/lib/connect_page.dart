import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'api.dart';
import 'core/device.dart';
import 'core/i18n.dart';
import 'core/networks.dart';
import 'motion.dart';
import 'parts.dart';

/// Führt durch die Schritte, die die Bridge für ein Netzwerk vorgibt.
class ConnectPage extends StatefulWidget {
  const ConnectPage({super.key, required this.api, required this.network});
  final Api api;
  final NetworkStyle network;
  @override
  State<ConnectPage> createState() => _ConnectPageState();
}

class _ConnectPageState extends State<ConnectPage> {
  LoginStep? _step;
  String? _error;
  bool _busy = true;
  bool _finished = false;
  Set<String> _known = const {};

  /// Mögliche Anmeldewege und der gerade benutzte.
  List<String> _flows = const [];
  int _flow = 0;

  /// Ab dem zweiten Schritt sagt die Bridge, woher ein Code kommt oder was falsch war.
  bool _further = false;
  Map<String, TextEditingController> _inputs = {};

  /// Felder früherer Schritte. Der letzte ist beim Überblenden noch kurz zu sehen.
  final _worn = <TextEditingController>[];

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
    for (final c in [..._worn, ..._inputs.values]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _start() => _run(() async {
        _known = await _connected();
        final available = await widget.api.flows(widget.network.id);
        _flows = [for (final f in widget.network.preferred) if (available.contains(f)) f];
        if (_flows.isEmpty) throw ApiException(tr('This network can\'t be connected here right now.'));
        return widget.api.start(widget.network.id, _flows[_flow % _flows.length]);
      });

  Future<Set<String>> _connected() async =>
      {for (final a in await widget.api.accounts(widget.network.id)) if (a.ok) a.id};

  /// Wartet auf die Bestätigung. Beim Wechsel in die andere App kappt Android
  /// oft die Verbindung, die Bridge macht trotzdem weiter. Dann zählt, ob das
  /// Konto am Ende verbunden ist.
  Future<LoginStep> _confirm(LoginStep step) async {
    try {
      return await widget.api.submit(widget.network.id, step);
    } on ApiException catch (e) {
      if (e.status != null && e.status! < 500) rethrow;
      for (var i = 0; i < 60 && mounted; i++) {
        await Future<void>.delayed(const Duration(seconds: 2));
        try {
          if ((await _connected()).difference(_known).isNotEmpty) return LoginStep(const {'type': 'complete'});
        } on ApiException catch (_) {
          // Noch ohne Netz, gleich wieder versuchen.
        }
      }
      rethrow;
    }
  }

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
      _worn.addAll(_inputs.values);
      setState(() {
        _further = _step != null;
        _step = next;
        _busy = false;
        _inputs = {
          if (next.type == 'user_input')
            for (final f in next.fields) f.id: TextEditingController(text: f.options.firstOrNull ?? f.initial)
        };
      });
      // Codes werden angezeigt, während die Bridge auf die Bestätigung wartet.
      if (next.type == 'display_and_wait') {
        unawaited(_run(() => _confirm(next)));
      } else if (next.type == 'cookies' && Device.android) {
        unawaited(_run(() async {
          final values = await Device.instance.webLogin(next.params);
          if (values == null) throw ApiException(tr('Sign-in was cancelled.'));
          return widget.api.submit(widget.network.id, next, values);
        }));
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = trBridge(e.message);
        _finished = true;
      });
    }
  }

  void _submit() =>
      _run(() => widget.api.submit(widget.network.id, _step!, {for (final e in _inputs.entries) e.key: e.value.text.trim()}));

  void _retry({bool other = false}) {
    setState(() {
      if (other) _flow++;
      _step = null;
      _finished = false;
    });
    _start();
  }

  /// Felder, die sich selbst erklären.
  static String? _usual(LoginField f) => switch (f.type) {
        'phone_number' => tr('Phone number'),
        'email' => tr('Email address'),
        'username' => tr('Username or email'),
        // Auch eine PIN kommt als Passwort.
        'password' when f.name.toLowerCase() == 'password' => tr('Password'),
        '2fa_code' => tr('Verification code'),
        _ => null,
      };
  static String _label(LoginField f) => _usual(f) ?? trBridge(f.name);

  static String? _help(LoginField f) => f.type == 'phone_number'
      ? tr('With country code, for example +49')
      : f.description.isEmpty ? null : trBridge(f.description);

  Widget _display(LoginStep s, ThemeData t) => switch (s.displayType) {
        'qr' => Center(
            child: Container(
                color: Colors.white,
                padding: const EdgeInsets.all(16),
                child: QrImageView(data: s.displayData, size: 260, semanticsLabel: tr('QR code to connect')))),
        'code' || 'emoji' => Column(children: [
            SelectableText(s.displayData,
                textAlign: TextAlign.center,
                style: t.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w600, letterSpacing: 2)),
            if (s.displayType == 'code')
              TextButton.icon(
                  onPressed: () => Clipboard.setData(ClipboardData(text: s.displayData)),
                  icon: const Icon(Icons.copy_outlined),
                  label: Text(tr('Copy code'))),
          ]),
        _ => const Center(child: Busy()),
      };

  List<Widget> _content(ThemeData t) {
    final s = _step;
    if (_error != null) {
      return [
        Semantics(liveRegion: true, child: Text(_error!, style: t.textTheme.bodyLarge)),
        const SizedBox(height: 24),
        FilledButton(onPressed: _retry, child: Text(tr('Try again'))),
        if (_flows.length > 1) ...[
          const SizedBox(height: 8),
          TextButton(onPressed: () => _retry(other: true), child: Text(tr('Try another way'))),
        ],
      ];
    }
    if (s == null) return const [Center(child: Busy())];
    return switch (s.type) {
      'user_input' => [
          if (s.instructions.isNotEmpty && (_further || s.fields.any((f) => _usual(f) == null))) ...[
            Semantics(liveRegion: true, child: Text(trBridge(s.instructions))),
            const SizedBox(height: 20)
          ],
          for (final image in s.images) ...[
            Image.memory(image, semanticLabel: tr('Image for this step'), gaplessPlayback: true),
            const SizedBox(height: 20)
          ],
          for (final f in s.fields) ...[
            if (f.options.isNotEmpty)
              // Die Bridge erwartet ihren eigenen Text zurück, nicht die Übersetzung.
              DropdownMenu<String>(
                  initialSelection: _inputs[f.id]!.text,
                  onSelected: (o) => _inputs[f.id]!.text = o ?? '',
                  requestFocusOnTap: false,
                  label: Text(_label(f)),
                  expandedInsets: EdgeInsets.zero,
                  dropdownMenuEntries: [for (final o in f.options) DropdownMenuEntry(value: o, label: trBridge(o))])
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
                      helperText: _help(f),
                      helperMaxLines: 3)),
            const SizedBox(height: 16),
          ],
          FilledButton(onPressed: _busy ? null : _submit, child: Swap(child: Text(key: ValueKey(_busy), _busy ? tr('Please wait …') : tr('Next')))),
        ],
      'display_and_wait' => [
          Text(
              s.displayType == 'code'
                  ? tr('Open the notification from {0} and enter this code there.', [widget.network.name])
                  : s.displayType == 'qr'
                      ? widget.network.scanHint
                      : trBridge(s.instructions),
              style: t.textTheme.bodyLarge),
          const SizedBox(height: 24),
          _display(s, t),
          const SizedBox(height: 24),
          Text(tr('Waiting for confirmation …'), textAlign: TextAlign.center, style: t.textTheme.bodyMedium),
        ],
      'cookies' when Device.android => const [Center(child: Busy())],
      'cookies' => [
          Text(tr('{0} can only be connected in the Android app. After that, its chats appear here too.', [widget.network.name]),
              style: t.textTheme.bodyLarge)
        ],
      _ => [Text(tr('This sign-in method isn\'t supported in this version yet.'), style: t.textTheme.bodyLarge)],
    };
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Connect {0}', [widget.network.name]))),
      body: Align(
        alignment: Alignment.topCenter,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Swap(
                  slide: const Offset(0.06, 0),
                  alignment: Alignment.topCenter,
                  child: Column(
                      key: ValueKey(_error ?? _step),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: _content(t)))),
        ),
      ),
    );
  }
}
