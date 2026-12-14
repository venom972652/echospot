import 'package:material_ui/material_ui.dart';

import '../models/place.dart';

/// The icon used for each category, so every card looks the same.
IconData iconForCategory(PlaceCategory category) {
  switch (category) {
    case PlaceCategory.historic:
      return Icons.account_balance_outlined;
    case PlaceCategory.park:
      return Icons.park_outlined;
    case PlaceCategory.restaurant:
      return Icons.restaurant_outlined;
    case PlaceCategory.attraction:
      return Icons.photo_camera_outlined;
    case PlaceCategory.other:
      return Icons.place_outlined;
  }
}
