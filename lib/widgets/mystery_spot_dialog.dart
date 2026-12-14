import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../models/place.dart';
import '../utils/app_colors.dart';
import '../utils/category_style.dart';

/// The Mystery Spot experience: a short suspense animation, then one random
/// place from the list that is currently loaded.
///
/// Closes with the chosen [Place] when the user taps "Open details".
class MysterySpotDialog extends StatefulWidget {
  const MysterySpotDialog({super.key, required this.places, this.random});

  final List<Place> places;
  final Random? random;

  @override
  State<MysterySpotDialog> createState() => _MysterySpotDialogState();
}

class _MysterySpotDialogState extends State<MysterySpotDialog>
    with SingleTickerProviderStateMixin {
  static const List<String> _suspenseLines = <String>[
    'Listening to the city...',
    'Following an old rumour...',
    'Checking hidden corners...',
    'Almost there...',
  ];

  late final AnimationController _controller;
  late final Place _chosen;
  bool _revealed = false;

  @override
  void initState() {
    super.initState();
    final Random random = widget.random ?? Random();
    _chosen = widget.places[random.nextInt(widget.places.length)];

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..addStatusListener((AnimationStatus status) {
      if (status == AnimationStatus.completed && mounted) {
        setState(() => _revealed = true);
      }
    });
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.charcoal,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: AppColors.divider),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            child: _revealed ? _buildReveal(context) : _buildSuspense(context),
          ),
        ),
      ),
    );
  }

  Widget _buildSuspense(BuildContext context) {
    return Column(
      key: const ValueKey<String>('suspense'),
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        AnimatedBuilder(
          animation: _controller,
          builder: (BuildContext context, Widget? child) {
            final int lineIndex =
                (_controller.value * _suspenseLines.length)
                    .floor()
                    .clamp(0, _suspenseLines.length - 1);
            return Column(
              children: <Widget>[
                RotationTransition(
                  turns: Tween<double>(begin: 0, end: 1.5).animate(
                    CurvedAnimation(
                      parent: _controller,
                      curve: Curves.easeInOut,
                    ),
                  ),
                  child: Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      color: AppColors.amber.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(
                        color: AppColors.amber.withValues(alpha: 0.4),
                      ),
                    ),
                    child: const Center(
                      child: Text(
                        '?',
                        style: TextStyle(
                          fontSize: 40,
                          fontWeight: FontWeight.w700,
                          color: AppColors.amber,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                Text(
                  _suspenseLines[lineIndex],
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: _controller.value,
            minHeight: 6,
            backgroundColor: AppColors.charcoalLight,
            color: AppColors.amber,
          ),
        ),
      ],
    );
  }

  Widget _buildReveal(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    return Column(
      key: const ValueKey<String>('reveal'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          'Your mystery spot',
          textAlign: TextAlign.center,
          style: text.bodySmall?.copyWith(
            color: AppColors.amber,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.navy,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.divider),
          ),
          child: Column(
            children: <Widget>[
              Icon(
                iconForCategory(_chosen.category),
                color: AppColors.amber,
                size: 34,
              ),
              const SizedBox(height: 12),
              Text(
                _chosen.name,
                textAlign: TextAlign.center,
                style: text.titleLarge,
              ),
              const SizedBox(height: 6),
              Text(
                '${_chosen.category.label}  ·  ${_chosen.coordinates}',
                textAlign: TextAlign.center,
                style: text.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: () => Navigator.of(context).pop(_chosen),
          icon: const Icon(Icons.arrow_forward, size: 20),
          label: const Text('Open details'),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Maybe later'),
        ),
      ],
    );
  }
}
