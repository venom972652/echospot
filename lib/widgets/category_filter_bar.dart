import 'package:material_ui/material_ui.dart';

import '../models/place.dart';
import '../utils/app_colors.dart';

/// The horizontal row of category chips above the Discover list.
class CategoryFilterBar extends StatelessWidget {
  const CategoryFilterBar({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final PlaceCategory? selected;
  final ValueChanged<PlaceCategory?> onSelected;

  @override
  Widget build(BuildContext context) {
    final List<PlaceCategory?> options = <PlaceCategory?>[
      null,
      ...PlaceCategory.values,
    ];

    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        itemCount: options.length,
        separatorBuilder: (BuildContext context, int index) =>
            const SizedBox(width: 8),
        itemBuilder: (BuildContext context, int index) {
          final PlaceCategory? category = options[index];
          final bool isSelected = category == selected;

          return ChoiceChip(
            label: Text(category?.label ?? 'All'),
            selected: isSelected,
            onSelected: (bool value) => onSelected(category),
            showCheckmark: false,
            backgroundColor: AppColors.charcoal,
            selectedColor: AppColors.amber,
            side: BorderSide(
              color: isSelected ? AppColors.amber : AppColors.divider,
            ),
            labelStyle: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: isSelected ? AppColors.navyDeep : AppColors.textSecondary,
            ),
          );
        },
      ),
    );
  }
}
