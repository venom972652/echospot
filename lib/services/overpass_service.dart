import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/place.dart';

/// A friendly error for anything that goes wrong while talking to Overpass,
/// so the screens can show [message] directly to the user.
class OverpassException implements Exception {
  const OverpassException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Talks to the free Overpass API (OpenStreetMap) and returns real places.
///
/// The service keeps the last successful answer in memory, so a second visit
/// to the Discover screen is instant and a lost connection still shows the
/// places that were loaded before.
class OverpassService {
  OverpassService({
    http.Client? client,
    this.requestTimeout = const Duration(seconds: 25),
    this.cacheDuration = const Duration(minutes: 10),
  }) : _client = client ?? http.Client();

  final http.Client _client;

  /// How long a single request may take before it is treated as failed.
  final Duration requestTimeout;

  /// How long a cached answer is used before asking Overpass again.
  final Duration cacheDuration;

  /// The public Overpass servers. Only the main one answered reliably when
  /// this was written, so the list starts with it; add a working mirror here
  /// if you find one.
  static const List<String> endpoints = <String>[
    'https://overpass-api.de/api/interpreter',
  ];

  /// How many times one endpoint is tried before giving up. Overpass asks
  /// clients to retry with a short pause when it is busy.
  static const int attemptsPerEndpoint = 2;

  /// The pause between two attempts.
  static const Duration retryDelay = Duration(seconds: 3);

  /// The default area is Alexandria. Change these four numbers to support
  /// another city later.
  static const double south = 31.05;
  static const double west = 29.75;
  static const double north = 31.35;
  static const double east = 30.15;

  static const int maxResults = 80;

  final Map<String, _CacheEntry> _cache = <String, _CacheEntry>{};
  List<Place> _lastSuccessful = <Place>[];
  DateTime? _lastSuccessfulAt;

  /// The most recent list that was loaded from the API. The Discover screen
  /// can show it when the network is down.
  List<Place> get lastSuccessfulPlaces => List<Place>.unmodifiable(_lastSuccessful);

  DateTime? get lastSuccessfulAt => _lastSuccessfulAt;

  bool get hasSavedPlaces => _lastSuccessful.isNotEmpty;

  /// Loads places from Overpass, or from the cache when the same request was
  /// made less than [cacheDuration] ago.
  ///
  /// Throws an [OverpassException] with a readable message when every
  /// endpoint fails.
  Future<List<Place>> fetchPlaces({
    PlaceCategory? category,
    String search = '',
    bool forceRefresh = false,
  }) async {
    final String key = _cacheKey(category, search);

    if (!forceRefresh) {
      final _CacheEntry? cached = _cache[key];
      if (cached != null && !cached.isExpired(cacheDuration)) {
        return cached.places;
      }
    }

    final String body = await _request(buildQuery(category));
    final List<Place> places = parsePlaces(body, search: search);

    _cache[key] = _CacheEntry(places, DateTime.now());
    if (places.isNotEmpty) {
      _lastSuccessful = places;
      _lastSuccessfulAt = DateTime.now();
    }
    return places;
  }

  /// Forgets every cached answer.
  void clearCache() {
    _cache.clear();
  }

  /// Builds the Overpass QL query for one category, inside the Alexandria box.
  ///
  /// `nwr` means node, way or relation, so parks and museums are found too,
  /// not only points.
  String buildQuery(PlaceCategory? category) {
    final String bbox = '$south,$west,$north,$east';
    final StringBuffer query = StringBuffer()
      ..writeln('[out:json][timeout:25];')
      ..writeln('(');
    for (final String filter in _filtersFor(category)) {
      query.writeln('  nwr["name"]$filter($bbox);');
    }
    query
      ..writeln(');')
      ..writeln('out center $maxResults;');
    return query.toString();
  }

  /// Turns the JSON text that Overpass returns into a list of [Place].
  ///
  /// Elements without a name or coordinates are dropped, the search text is
  /// applied to the name, and the result is sorted alphabetically.
  List<Place> parsePlaces(String responseBody, {String search = ''}) {
    final Object? decoded;
    try {
      decoded = jsonDecode(responseBody);
    } on FormatException {
      throw const OverpassException(
        'The places service sent something we could not read. Please try again.',
      );
    }

    if (decoded is! Map<String, dynamic>) {
      throw const OverpassException(
        'The places service sent an unexpected answer. Please try again.',
      );
    }

    final Object? elements = decoded['elements'];
    if (elements is! List<dynamic>) {
      return <Place>[];
    }

    final List<Place> places = elements
        .whereType<Map<String, dynamic>>()
        .map(Place.tryFromOverpassElement)
        .whereType<Place>()
        .toList();

    final String needle = search.trim().toLowerCase();
    final List<Place> filtered = needle.isEmpty
        ? places
        : places
              .where(
                (Place place) => place.name.toLowerCase().contains(needle),
              )
              .toList();

    filtered.sort(
      (Place a, Place b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
    return filtered;
  }

  Future<String> _request(String query) async {
    Object? lastError;

    for (final String endpoint in endpoints) {
      for (int attempt = 1; attempt <= attemptsPerEndpoint; attempt++) {
        try {
          final http.Response response = await _client
              .post(
                Uri.parse(endpoint),
                headers: const <String, String>{
                  'User-Agent': 'EchoSpot/1.0 (Flutter university project)',
                  'Accept': 'application/json',
                },
                body: <String, String>{'data': query},
              )
              .timeout(requestTimeout);

          if (response.statusCode == 200) {
            // A busy or broken server can answer 200 with an HTML error page,
            // so the body itself is checked before it is used.
            final String body = response.body.trimLeft();
            if (body.startsWith('{')) {
              return response.body;
            }
            lastError = 'The server is busy.';
          } else {
            lastError = 'The server answered with code ${response.statusCode}.';
          }
        } on TimeoutException {
          lastError = 'The request took too long.';
        } on http.ClientException catch (error) {
          lastError = error.message;
        } on Exception catch (error) {
          lastError = error.toString();
        }

        if (attempt < attemptsPerEndpoint) {
          await Future<void>.delayed(retryDelay);
        }
      }
    }

    final String reason = lastError == null ? '' : ' ($lastError)';
    throw OverpassException(
      'Could not reach the places service. Check your internet connection '
      'and try again.$reason',
    );
  }

  List<String> _filtersFor(PlaceCategory? category) {
    const List<String> historic = <String>['["historic"]'];
    const List<String> parks = <String>[
      '["leisure"="park"]',
      '["leisure"="garden"]',
      '["landuse"="grass"]',
    ];
    const List<String> food = <String>[
      '["amenity"="restaurant"]',
      '["amenity"="cafe"]',
      '["amenity"="fast_food"]',
    ];
    const List<String> attractions = <String>[
      '["tourism"="attraction"]',
      '["tourism"="museum"]',
      '["tourism"="viewpoint"]',
      '["tourism"="artwork"]',
    ];

    switch (category) {
      case null:
        return <String>[...historic, ...parks, ...food, ...attractions];
      case PlaceCategory.historic:
        return historic;
      case PlaceCategory.park:
        return parks;
      case PlaceCategory.restaurant:
        return food;
      case PlaceCategory.attraction:
        return attractions;
      case PlaceCategory.other:
        return <String>['["tourism"]'];
    }
  }

  String _cacheKey(PlaceCategory? category, String search) {
    final String name = category?.name ?? 'all';
    return '$name|${search.trim().toLowerCase()}';
  }
}

class _CacheEntry {
  const _CacheEntry(this.places, this.savedAt);

  final List<Place> places;
  final DateTime savedAt;

  bool isExpired(Duration duration) =>
      DateTime.now().difference(savedAt) > duration;
}
