import 'package:flutter/foundation.dart';

import '../models/place.dart';
import '../models/place_photo.dart';
import '../services/place_photo_service.dart';

/// Holds the photos found for the places on screen, so a card that rebuilds
/// does not search again.
class PlacePhotoProvider extends ChangeNotifier {
  PlacePhotoProvider({PlacePhotoService? service})
    : _service = service ?? WikipediaPlacePhotoService();

  final PlacePhotoService _service;

  final Map<String, PlacePhoto?> _photos = <String, PlacePhoto?>{};
  final Set<String> _inFlight = <String>{};
  bool _disposed = false;

  PlacePhoto? photoFor(String placeId) => _photos[placeId];

  /// True while the first lookup for this place is running.
  bool isLoading(String placeId) => _inFlight.contains(placeId);

  /// Asks for a photo once per place. Safe to call from build.
  void request(Place place) {
    if (_photos.containsKey(place.id) || _inFlight.contains(place.id)) {
      return;
    }
    // A Wikipedia place already arrives with its own thumbnail, so there is
    // nothing to search for.
    final String? known = place.imageUrl;
    if (known != null && known.isNotEmpty) {
      _photos[place.id] = PlacePhoto(
        url: known,
        articleTitle: place.articleTitle ?? 'Wikipedia',
      );
      _notify();
      return;
    }
    _inFlight.add(place.id);
    _service.photoFor(place).then((PlacePhoto? photo) {
      _photos[place.id] = photo;
      _inFlight.remove(place.id);
      _notify();
    });
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
