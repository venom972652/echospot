import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/place.dart';
import '../services/places_service.dart';

/// A small search of real places, used by the place picker inside
/// Create an Echo.
///
/// It is separate from DiscoverProvider so searching for a place while writing
/// a story never disturbs the list on the Discover tab.
class PlaceSearchProvider extends ChangeNotifier {
  PlaceSearchProvider({PlacesService? service})
    : _service = service ?? PlacesService();

  final PlacesService _service;

  List<Place> _results = <Place>[];
  bool _isLoading = false;
  String? _errorMessage;
  String _query = '';
  Timer? _debounce;
  int _requestId = 0;
  bool _disposed = false;

  List<Place> get results => List<Place>.unmodifiable(_results);
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String get query => _query;

  /// Runs once when the picker opens, so the user sees places straight away.
  Future<void> loadInitial() {
    if (_results.isNotEmpty) {
      return Future<void>.value();
    }
    return _run();
  }

  /// Called on every keystroke; waits 400 ms before asking the places service.
  void searchChanged(String text) {
    _query = text;
    _notify();
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _run);
  }

  Future<void> retry() => _run();

  Future<void> _run() async {
    final int requestId = ++_requestId;
    _isLoading = true;
    _errorMessage = null;
    _notify();

    try {
      final PlacesResult result = await _service.fetchPlaces(
        search: _query,
        forceRefresh: true,
      );
      final List<Place> places = result.places;
      if (requestId != _requestId) {
        return;
      }
      _results = places;
    } on PlacesException catch (error) {
      if (requestId != _requestId) {
        return;
      }
      _results = <Place>[];
      _errorMessage = error.message;
    } finally {
      if (requestId == _requestId) {
        _isLoading = false;
        _notify();
      }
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
    _debounce?.cancel();
    super.dispose();
  }
}
