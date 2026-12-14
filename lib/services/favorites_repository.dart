import '../models/place.dart';

/// The contract the screens use for saved places.
///
/// Phase 5 adds a Firestore implementation (collection `favorites`) that
/// stores placeId, placeName and the coordinates.
abstract class FavoritesRepository {
  Future<List<Place>> favoritesForUser(String userId);

  Future<void> addFavorite(String userId, Place place);

  Future<void> removeFavorite(String userId, String placeId);
}

/// Keeps the favourites in memory for now.
class InMemoryFavoritesRepository implements FavoritesRepository {
  final Map<String, List<Place>> _byUser = <String, List<Place>>{};

  @override
  Future<List<Place>> favoritesForUser(String userId) async {
    return List<Place>.unmodifiable(_byUser[userId] ?? const <Place>[]);
  }

  @override
  Future<void> addFavorite(String userId, Place place) async {
    final List<Place> favorites = _byUser.putIfAbsent(
      userId,
      () => <Place>[],
    );
    if (favorites.any((Place saved) => saved.id == place.id)) {
      return;
    }
    favorites.add(place);
  }

  @override
  Future<void> removeFavorite(String userId, String placeId) async {
    _byUser[userId]?.removeWhere((Place saved) => saved.id == placeId);
  }
}
