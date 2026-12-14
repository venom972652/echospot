import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import 'auth_screen.dart';
import 'main_shell.dart';
import 'splash_screen.dart';

/// Decides what the app shows on launch: the splash while the saved session
/// is restored, the welcome screen when signed out, or the app shell.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final AuthProvider auth = context.watch<AuthProvider>();

    if (auth.isInitializing) {
      return const SplashScreen();
    }
    return auth.isSignedIn ? const MainShell() : const AuthScreen();
  }
}
