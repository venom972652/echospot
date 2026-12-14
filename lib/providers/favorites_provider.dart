import 'package:flutter/foundation.dart';

import '../models/place.dart';
import '../services/favorites_repository.dart';

/// Holds the saved places of the signed in user.
class FavoritesProvider extends ChangeNotifier {
  FavoritesProvider({FavoritesRepository? repository})
    : _repository = repository ?? InMemoryFavoritesRepository();

  final FavoritesRepository _repository;

  List<Place> _favorites = <Place>[];
  bool _isLoading = false;

  List<Place> get favorites => List<Place>.unmodifiable(_favorites);
  bool get isLoading => _isLoading;

  bool isFavorite(String placeId) =>
      _favorites.any((Place place) => place.id == placeId);

  Future<void> load(String userId) async {
    _isLoading = true;
    notifyListeners();
    try {
      _favorites = await _repository.favoritesForUser(userId);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Adds the place, or removes it when it is already saved.
  Future<void> toggle({required String userId, required Place place}) async {
    if (isFavorite(place.id)) {
      await _repository.removeFavorite(userId, place.id);
    } else {
      await _repository.addFavorite(userId, place);
    }
    _favorites = await _repository.favoritesForUser(userId);
    notifyListeners();
  }
}
