import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/navigation_provider.dart';
import 'create_echo_screen.dart';
import 'discover_screen.dart';
import 'profile_screen.dart';

/// The shell that holds the tab screens and the bottom navigation bar.
///
/// IndexedStack keeps every tab alive, so switching tabs does not reload
/// the screen. Place Details and Authentication are opened on top of the
/// shell with Navigator.pushNamed, which is the normal flow for those two.
class MainShell extends StatelessWidget {
  const MainShell({super.key});

  static const List<Widget> _screens = <Widget>[
    DiscoverScreen(),
    CreateEchoScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final NavigationProvider navigation = context.watch<NavigationProvider>();

    return Scaffold(
      body: IndexedStack(index: navigation.currentIndex, children: _screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigation.currentIndex,
        onDestinationSelected: navigation.selectTab,
        destinations: const <NavigationDestination>[
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore),
            label: 'Discover',
          ),
          NavigationDestination(
            icon: Icon(Icons.add_circle_outline),
            selectedIcon: Icon(Icons.add_circle),
            label: 'Create',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
