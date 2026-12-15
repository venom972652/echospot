import 'dart:async';

import '../models/place.dart';

/// The contract the screens use for saved places.
///
/// Reads are streams, so the profile updates the moment a place is saved from
/// the details screen. [FirestoreFavoritesRepository] backs this with Firestore
/// snapshots; [InMemoryFavoritesRepository] keeps the tests offline.
abstract class FavoritesRepository {
  Stream<List<Place>> watchFavorites(String userId);

  Future<void> addFavorite(String userId, Place place);

  Future<void> removeFavorite(String userId, String placeId);
}

/// Keeps the favourites in memory for now.
class InMemoryFavoritesRepository implements FavoritesRepository {
  final Map<String, List<Place>> _byUser = <String, List<Place>>{};
  final StreamController<void> _changes = StreamController<void>.broadcast();

  @override
  Stream<List<Place>> watchFavorites(String userId) async* {
    yield _forUser(userId);
    await for (final void _ in _changes.stream) {
      yield _forUser(userId);
    }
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
    _changes.add(null);
  }

  @override
  Future<void> removeFavorite(String userId, String placeId) async {
    final List<Place>? favorites = _byUser[userId];
    if (favorites == null) {
      return;
    }
    final int before = favorites.length;
    favorites.removeWhere((Place saved) => saved.id == placeId);
    if (favorites.length != before) {
      _changes.add(null);
    }
  }

  List<Place> _forUser(String userId) =>
      List<Place>.unmodifiable(_byUser[userId] ?? const <Place>[]);
}
