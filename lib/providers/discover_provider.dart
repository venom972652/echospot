import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/place.dart';
import '../services/overpass_service.dart';

/// Loads places from Overpass and holds everything the Discover screen needs:
/// the category filter, the search text, the loading state and the error.
class DiscoverProvider extends ChangeNotifier {
  DiscoverProvider({OverpassService? service})
    : _service = service ?? OverpassService();

  final OverpassService _service;

  PlaceCategory? _category;
  String _search = '';
  List<Place> _places = <Place>[];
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
      final List<Place> places = await _service.fetchPlaces(
        category: _category,
        search: _search,
        forceRefresh: forceRefresh,
      );
      if (requestId != _requestId) {
        return;
      }
      _places = places;
    } on OverpassException catch (error) {
      if (requestId != _requestId) {
        return;
      }
      if (_service.hasSavedPlaces) {
        _places = _service.lastSuccessfulPlaces;
        _showingSavedResults = true;
        _errorMessage = error.message;
      } else {
        _places = <Place>[];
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
