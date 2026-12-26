import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'theme.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.api, required this.theme, required this.onLogout});
  final Api api;
  final ThemeSettings theme;
  final VoidCallback onLogout;

  Future<void> _logout(BuildContext context) async {
    Navigator.of(context).pop();
    try {
      await api.logout();
    } on ApiException {
      // Auch ohne Verbindung zum Server lokal abmelden.
    }
    onLogout();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    Widget title(String s) =>
        Padding(padding: const EdgeInsets.only(top: 28, bottom: 12), child: Text(s, style: t.textTheme.titleMedium));
    return Scaffold(
      appBar: AppBar(title: const Text('Einstellungen')),
      body: ListenableBuilder(
        listenable: theme,
        builder: (context, _) => Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(padding: const EdgeInsets.symmetric(horizontal: 20), children: [
              title('Darstellung'),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final (look, label) in const [
                  (Look.system, 'Wie das Gerät'),
                  (Look.light, 'Hell'),
                  (Look.dark, 'Dunkel'),
                  (Look.black, 'Schwarz'),
                ])
                  ChoiceChip(
                      label: Text(label), selected: theme.look == look, onSelected: (_) => theme.update(look: look)),
              ]),
              title('Farbe'),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final MapEntry(key: name, value: color) in accents.entries)
                  ChoiceChip(
                      avatar: CircleAvatar(backgroundColor: color),
                      showCheckmark: false,
                      label: Text(name),
                      selected: theme.accent == name,
                      onSelected: (_) => theme.update(accent: name)),
              ]),
              title('Schriftgröße'),
              Slider(
                  value: theme.textScale,
                  min: 0.9,
                  max: 1.4,
                  divisions: 5,
                  label: '${(theme.textScale * 100).round()} %',
                  onChanged: (v) => theme.update(textScale: v)),
              title('Konto'),
              Text(api.session.userId),
              const SizedBox(height: 12),
              Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton(onPressed: () => _logout(context), child: const Text('Abmelden'))),
              const SizedBox(height: 32),
            ]),
          ),
        ),
      ),
    );
  }
}
