import 'package:flutter/foundation.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'core/account.dart';
import 'core/device.dart';
import 'core/files.dart';
import 'home.dart';
import 'theme.dart';
import 'core/i18n.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Device.instance
    ..claimRightClick()
    ..claimDrops();
  await initializeDateFormatting();
  clearCaptures().ignore();
  final prefs = await SharedPreferences.getInstance();
  final account = await AccountService.create(prefs);
  runApp(A11App(theme: ThemeSettings(prefs, account.client), account: account));
}

class A11App extends StatelessWidget {
  const A11App({super.key, required this.theme, required this.account});
  final ThemeSettings theme;
  final AccountService account;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([theme, account]),
        builder: (context, _) => MaterialApp(
          title: 'A11Chats',
          debugShowCheckedModeBanner: false,
          locale: Locale(language),
          supportedLocales: [for (final l in languages.keys) Locale(l)],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: theme.theme(Brightness.light),
          darkTheme: theme.theme(Brightness.dark),
          themeMode: theme.mode,
          builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(MediaQuery.textScalerOf(context).scale(1) * theme.textScale)),
              child: child!),
          home: account.loggedIn ? Home(account: account, theme: theme) : LoginPage(account: account),
        ),
      );
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.account});
  final AccountService account;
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
      // Erst den Hinweis zeichnen, dann rechnet die Schlüsselableitung.
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await widget.account.login(parseServer(_server.text), _user.text, _password.text);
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
                  Text('A11Chats',
                      style: t.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w700, color: t.colorScheme.primary)),
                  const SizedBox(height: 4),
                  Text(tr('All your chats in one place, on your own server.'), style: t.textTheme.bodyLarge),
                  const SizedBox(height: 32),
                  if (!kIsWeb) ...[
                    TextField(
                        controller: _server,
                        keyboardType: TextInputType.url,
                        autocorrect: false,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(labelText: tr('Server address'), hintText: 'chat.example.org')),
                    const SizedBox(height: 16),
                  ],
                  TextField(
                      controller: _user,
                      autocorrect: false,
                      autofillHints: const [AutofillHints.username],
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(labelText: tr('Username'))),
                  const SizedBox(height: 16),
                  TextField(
                      controller: _password,
                      obscureText: !_show,
                      autofillHints: const [AutofillHints.password],
                      onSubmitted: (_) => _submit(),
                      decoration: InputDecoration(
                          labelText: tr('Password'),
                          suffixIcon: IconButton(
                              tooltip: _show ? tr('Hide password') : tr('Show password'),
                              icon: Icon(_show ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                              onPressed: () => setState(() => _show = !_show)))),
                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    Semantics(liveRegion: true, child: Text(_error!, style: TextStyle(color: t.colorScheme.error))),
                  ],
                  const SizedBox(height: 24),
                  FilledButton(onPressed: _busy ? null : _submit, child: Text(_busy ? tr('Signing in …') : tr('Sign in'))),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
