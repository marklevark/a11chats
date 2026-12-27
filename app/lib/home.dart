import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart' show Membership;

import 'chats/chats_page.dart';
import 'core/account.dart';
import 'core/device.dart';
import 'core/networks.dart';
import 'core/updates.dart';
import 'networks_page.dart';
import 'permissions_page.dart';
import 'settings_page.dart';
import 'theme.dart';
import 'core/i18n.dart';

class Home extends StatefulWidget {
  const Home({super.key, required this.account, required this.theme});
  final AccountService account;
  final ThemeSettings theme;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  int _tab = 0;
  late final List<StreamSubscription<void>> _incoming;
  late final _api = widget.account.api;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Wer über eine Benachrichtigung oder das Teilen kommt, landet danach bei den Chats.
    _incoming = [
      Device.instance.opened.listen((_) => _show(0)),
      Device.instance.shared.listen((_) => _show(0)),
    ];
    Updates.instance.start();
    WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? PermissionsPage.showOnce(context, widget.account.connection?.settled) : null);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final s in _incoming) {
      s.cancel();
    }
    super.dispose();
  }

  /// Der Hintergrunddienst hält die App am Leben, auch wenn sie geschlossen wurde.
  /// Beim nächsten Öffnen soll sie trotzdem mit den Chats beginnen.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.detached) _show(0);
  }

  void _show(int tab) => mounted && tab != _tab ? setState(() => _tab = tab) : null;

  @override
  Widget build(BuildContext context) {
    final items = [
      (Icons.forum_outlined, Icons.forum, tr('Chats')),
      (Icons.hub_outlined, Icons.hub, tr('Networks')),
      (Icons.tune_outlined, Icons.tune, tr('Settings')),
    ];
    final pages = IndexedStack(index: _tab, children: [
      ChatsPage(account: widget.account, theme: widget.theme, onOpenNetworks: () => _show(1)),
      NetworksPage(
          api: _api,
          onLogout: widget.account.logout,
          chatsLeft: (id) => widget.account.client.rooms
              .where((r) => r.membership == Membership.join && !r.isBridgeControl && r.network?.id == id)
              .length,
          changes: widget.account.client.onSync.stream,
          imports: widget.account.imports),
      SettingsPage(account: widget.account, theme: widget.theme),
    ]);
    final layout = LayoutBuilder(builder: (context, box) {
      if (box.maxWidth >= 760) {
        return Scaffold(
            body: Row(children: [
          NavigationRail(
              selectedIndex: _tab,
              labelType: NavigationRailLabelType.all,
              onDestinationSelected: _show,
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
              onDestinationSelected: _show,
              destinations: [
                for (final (icon, active, label) in items)
                  NavigationDestination(icon: Icon(icon), selectedIcon: Icon(active), label: label),
              ]));
    });
    // Zurück führt erst zu den Chats und verlässt die App nur von dort.
    return PopScope(canPop: _tab == 0, onPopInvokedWithResult: (popped, _) => popped ? null : _show(0), child: layout);
  }
}
