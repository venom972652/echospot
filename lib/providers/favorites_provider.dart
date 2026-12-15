import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/place.dart';
import '../services/favorites_repository.dart';

/// Holds the saved places of the signed in user, kept live by a Firestore
/// snapshot stream.
class FavoritesProvider extends ChangeNotifier {
  FavoritesProvider({FavoritesRepository? repository})
    : _repository = repository ?? InMemoryFavoritesRepository();

  final FavoritesRepository _repository;

  List<Place> _favorites = <Place>[];
  StreamSubscription<List<Place>>? _subscription;
  String? _watchingUserId;
  bool _isLoading = false;
  String? _errorMessage;
  bool _disposed = false;

  List<Place> get favorites => List<Place>.unmodifiable(_favorites);
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  bool isFavorite(String placeId) =>
      _favorites.any((Place place) => place.id == placeId);

  void watch(String userId) {
    if (_watchingUserId == userId && _subscription != null) {
      return;
    }
    _subscription?.cancel();
    _watchingUserId = userId;
    _isLoading = true;
    _errorMessage = null;
    _subscription = _repository.watchFavorites(userId).listen(
      (List<Place> favorites) {
        _favorites = favorites;
        _isLoading = false;
        _errorMessage = null;
        _notify();
      },
      onError: (Object error) {
        _isLoading = false;
        _errorMessage =
            'Could not load your favourites. Check your connection and '
            'try again.';
        _notify();
      },
    );
    _notify();
  }

  Future<void> retry() async {
    final String? userId = _watchingUserId;
    if (userId == null) {
      return;
    }
    await _subscription?.cancel();
    _subscription = null;
    _watchingUserId = null;
    watch(userId);
  }

  /// Adds the place, or removes it when it is already saved.
  Future<void> toggle({required String userId, required Place place}) async {
    if (isFavorite(place.id)) {
      await _repository.removeFavorite(userId, place.id);
    } else {
      await _repository.addFavorite(userId, place);
    }
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _subscription?.cancel();
    super.dispose();
  }
}
