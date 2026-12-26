import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'chats/chats_page.dart';
import 'core/account.dart';
import 'networks_page.dart';
import 'settings_page.dart';
import 'theme.dart';

class Home extends StatefulWidget {
  const Home({super.key, required this.account, required this.theme});
  final AccountService account;
  final ThemeSettings theme;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int _tab = 0;
  late final _api = Api(widget.account.session);

  @override
  Widget build(BuildContext context) {
    const items = [
      (Icons.forum_outlined, Icons.forum, 'Chats'),
      (Icons.hub_outlined, Icons.hub, 'Netzwerke'),
      (Icons.tune_outlined, Icons.tune, 'Einstellungen'),
    ];
    final pages = IndexedStack(index: _tab, children: [
      ChatsPage(account: widget.account, theme: widget.theme, onOpenNetworks: () => setState(() => _tab = 1)),
      NetworksPage(api: _api, onLogout: widget.account.logout),
      SettingsPage(userId: _api.session.userId, theme: widget.theme, onLogout: widget.account.logout),
    ]);
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth >= 840) {
        return Scaffold(
            body: Row(children: [
          NavigationRail(
              selectedIndex: _tab,
              labelType: NavigationRailLabelType.all,
              onDestinationSelected: (i) => setState(() => _tab = i),
              destinations: [
                for (final (icon, active, label) in items)
                  NavigationRailDestination(icon: Icon(icon), selectedIcon: Icon(active), label: Text(label)),
              ]),
          const VerticalDivider(width: 1),
          Expanded(child: pages),
        ]));
      }
      return Scaffold(
          body: pages,
          bottomNavigationBar: NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: (i) => setState(() => _tab = i),
              destinations: [
                for (final (icon, active, label) in items)
                  NavigationDestination(icon: Icon(icon), selectedIcon: Icon(active), label: label),
              ]));
    });
  }
}
