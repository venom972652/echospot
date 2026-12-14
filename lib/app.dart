import 'package:material_ui/material_ui.dart';

import 'screens/auth_gate.dart';
import 'utils/app_theme.dart';

/// The root widget: it owns the MaterialApp and the theme.
///
/// The first screen is [AuthGate], which decides between the splash, the
/// welcome screen and the app shell.
class EchoSpotApp extends StatelessWidget {
  const EchoSpotApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EchoSpot',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      home: const AuthGate(),
    );
  }
}
