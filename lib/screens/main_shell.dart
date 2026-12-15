import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/app_notification.dart';
import '../providers/auth_provider.dart';
import '../providers/navigation_provider.dart';
import '../providers/notification_provider.dart';
import '../utils/app_colors.dart';
import 'create_echo_screen.dart';
import 'discover_screen.dart';
import 'profile_screen.dart';

/// The shell that holds the tab screens and the bottom navigation bar.
///
/// IndexedStack keeps every tab alive, so switching tabs does not reload the
/// screen. The shell also registers the device for push notifications once the
/// user is signed in, and shows a banner when a message arrives while the app
/// is open (Android shows nothing in that case).
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  static const List<Widget> _screens = <Widget>[
    DiscoverScreen(),
    CreateEchoScreen(),
    ProfileScreen(),
  ];

  StreamSubscription<AppNotification>? _notificationSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final NotificationProvider notifications = context
          .read<NotificationProvider>();
      notifications.syncForUser(context.read<AuthProvider>().currentUser);
      _notificationSubscription = notifications.foregroundMessages.listen(
        _showNotificationBanner,
      );
    });
  }

  @override
  void dispose() {
    _notificationSubscription?.cancel();
    super.dispose();
  }

  void _showNotificationBanner(AppNotification notification) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.charcoal,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 6),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              notification.title,
              style: const TextStyle(
                color: AppColors.amber,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (notification.body.isNotEmpty)
              Text(
                notification.body,
                style: const TextStyle(color: AppColors.textPrimary),
              ),
          ],
        ),
      ),
    );
  }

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
