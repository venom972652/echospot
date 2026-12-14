import 'package:material_ui/material_ui.dart';

import '../utils/app_colors.dart';

/// Shown for a moment while Firebase restores the session.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.navy,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: AppColors.amber.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: AppColors.amber.withValues(alpha: 0.4),
                ),
              ),
              child: const Icon(
                Icons.travel_explore,
                color: AppColors.amber,
                size: 34,
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'EchoSpot',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 18),
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ],
        ),
      ),
    );
  }
}
