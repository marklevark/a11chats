import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'networks_page.dart';
import 'theme.dart';

const _storage = FlutterSecureStorage();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final theme = ThemeSettings(await SharedPreferences.getInstance());
  Session? session;
  try {
    final saved = await _storage.read(key: 'session');
    if (saved != null) session = Session.decode(saved);
  } catch (_) {
    // Unlesbare Sitzung: einfach neu anmelden.
  }
  runApp(A11App(theme: theme, session: session));
}

class A11App extends StatefulWidget {
  const A11App({super.key, required this.theme, this.session});
  final ThemeSettings theme;
  final Session? session;
  @override
  State<A11App> createState() => _A11AppState();
}

class _A11AppState extends State<A11App> {
  late Session? _session = widget.session;

  Future<void> _setSession(Session? s) async {
    s == null ? await _storage.delete(key: 'session') : await _storage.write(key: 'session', value: s.encode());
    if (mounted) setState(() => _session = s);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.theme,
        builder: (context, _) => MaterialApp(
          title: 'a11chats',
          debugShowCheckedModeBanner: false,
          locale: const Locale('de'),
          supportedLocales: const [Locale('de')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: widget.theme.theme(Brightness.light),
          darkTheme: widget.theme.theme(Brightness.dark),
          themeMode: widget.theme.mode,
          builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(MediaQuery.textScalerOf(context).scale(1) * widget.theme.textScale)),
              child: child!),
          home: _session == null
              ? LoginPage(onLogin: _setSession)
              : NetworksPage(
                  key: ValueKey(_session!.token),
                  api: Api(_session!),
                  theme: widget.theme,
                  onLogout: () => _setSession(null)),
        ),
      );
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.onLogin});
  final Future<void> Function(Session) onLogin;
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  // Die Web-App kommt vom eigenen Server, dort ist die Adresse schon bekannt.
  final _server = TextEditingController(text: kIsWeb ? Uri.base.origin : '');
  final _user = TextEditingController();
  final _password = TextEditingController();
  String? _error;
  bool _busy = false;
  bool _show = false;

  @override
  void dispose() {
    _server.dispose();
    _user.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onLogin(await Api.login(parseServer(_server.text), _user.text, _password.text));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: AutofillGroup(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('a11chats',
                      style: t.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w700, color: t.colorScheme.primary)),
                  const SizedBox(height: 4),
                  Text('Alle Chats an einem Ort, auf deinem Server.', style: t.textTheme.bodyLarge),
                  const SizedBox(height: 32),
                  if (!kIsWeb) ...[
                    TextField(
                        controller: _server,
                        keyboardType: TextInputType.url,
                        autocorrect: false,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(labelText: 'Serveradresse', hintText: 'chat.example.org')),
                    const SizedBox(height: 16),
                  ],
                  TextField(
                      controller: _user,
                      autocorrect: false,
                      autofillHints: const [AutofillHints.username],
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(labelText: 'Benutzername')),
                  const SizedBox(height: 16),
                  TextField(
                      controller: _password,
                      obscureText: !_show,
                      autofillHints: const [AutofillHints.password],
                      onSubmitted: (_) => _submit(),
                      decoration: InputDecoration(
                          labelText: 'Passwort',
                          suffixIcon: IconButton(
                              tooltip: _show ? 'Passwort verbergen' : 'Passwort anzeigen',
                              icon: Icon(_show ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                              onPressed: () => setState(() => _show = !_show)))),
                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    Semantics(liveRegion: true, child: Text(_error!, style: TextStyle(color: t.colorScheme.error))),
                  ],
                  const SizedBox(height: 24),
                  FilledButton(onPressed: _busy ? null : _submit, child: Text(_busy ? 'Anmeldung läuft …' : 'Anmelden')),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
