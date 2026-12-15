import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/place.dart';
import '../services/places_service.dart';

/// Loads places and holds everything the Discover screen needs: the category
/// filter, the search text, the loading state, the error, and which source
/// answered.
class DiscoverProvider extends ChangeNotifier {
  DiscoverProvider({PlacesService? service})
    : _service = service ?? PlacesService();

  final PlacesService _service;

  PlaceCategory? _category;
  String _search = '';
  List<Place> _places = <Place>[];
  PlaceSource? _source;
  String? _fallbackNote;
  bool _isLoading = false;
  String? _errorMessage;
  bool _showingSavedResults = false;
  int _requestId = 0;
  Timer? _searchTimer;
  bool _disposed = false;

  PlaceCategory? get category => _category;
  String get search => _search;
  List<Place> get places => List<Place>.unmodifiable(_places);
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  /// Which service produced the list on screen. Null before the first load.
  PlaceSource? get source => _source;

  /// True when a source other than Wikipedia produced the list, so the screen
  /// can say where the places came from.
  bool get isFromFallback =>
      _source != null && _source != PlaceSource.wikipedia;

  /// The sentence explaining where the list came from when it was not the main
  /// source, for example "Wikipedia is not answering, so these places come
  /// from OpenStreetMap."
  String? get fallbackNote => _fallbackNote;

  /// True when the list comes from the last successful answer because the
  /// network failed.
  bool get showingSavedResults => _showingSavedResults;
  bool get hasPlaces => _places.isNotEmpty;
  bool get isEmpty => !_isLoading && _errorMessage == null && _places.isEmpty;

  /// Loads the list. Safe to call from initState and from the Retry button.
  Future<void> load({bool forceRefresh = false}) async {
    final int requestId = ++_requestId;
    _isLoading = true;
    _errorMessage = null;
    _showingSavedResults = false;
    _notify();

    try {
      final PlacesResult result = await _service.fetchPlaces(
        category: _category,
        search: _search,
        forceRefresh: forceRefresh,
      );
      if (requestId != _requestId) {
        return;
      }
      _places = result.places;
      _source = result.source;
      _fallbackNote = result.fallbackNote;
    } on PlacesException catch (error) {
      if (requestId != _requestId) {
        return;
      }
      if (_service.hasSavedPlaces) {
        _places = _service.lastSuccessfulPlaces;
        _source = _service.lastSource;
        _fallbackNote = null;
        _showingSavedResults = true;
        _errorMessage = error.message;
      } else {
        _places = <Place>[];
        _source = null;
        _fallbackNote = null;
        _errorMessage = error.message;
      }
    } finally {
      if (requestId == _requestId) {
        _isLoading = false;
        _notify();
      }
    }
  }

  /// Called when a filter chip is tapped. `null` means all categories.
  void selectCategory(PlaceCategory? category) {
    if (_category == category) {
      return;
    }
    _category = category;
    load();
  }

  /// Called on every keystroke; waits 400 ms so the API is not hit per letter.
  void searchChanged(String text) {
    _search = text;
    _notify();
    _searchTimer?.cancel();
    _searchTimer = Timer(const Duration(milliseconds: 400), () {
      load();
    });
  }

  void clearSearch() {
    if (_search.isEmpty) {
      return;
    }
    _search = '';
    _searchTimer?.cancel();
    load();
  }

  /// Clears the message after the user has seen the saved-results banner.
  void dismissError() {
    if (_errorMessage == null) {
      return;
    }
    _errorMessage = null;
    _notify();
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _searchTimer?.cancel();
    super.dispose();
  }
}
