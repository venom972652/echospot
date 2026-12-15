import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/place.dart';

/// A short reason why Wikipedia could not answer, kept separate from a full
/// sentence so the caller can put it in the middle of its own message.
class WikipediaPlacesException implements Exception {
  const WikipediaPlacesException(this.reason);

  /// Example: `Wikipedia did not answer`.
  final String reason;

  @override
  String toString() => reason;
}

/// Finds real places near a point with the MediaWiki GeoSearch API.
///
/// This is the second data source behind [Place], used when Overpass is busy or
/// unreachable. It needs no API key and no account: one GET request returns the
/// notable places around Alexandria with their coordinates, a thumbnail and the
/// opening lines of the article.
class WikipediaPlacesService {
  WikipediaPlacesService({
    http.Client? client,
    this.centerLatitude = 31.2001,
    this.centerLongitude = 29.9187,
    this.radiusMeters = 10000,
    this.limit = 30,
    this.thumbnailSize = 480,
    this.requestTimeout = const Duration(seconds: 15),
    this.cacheDuration = const Duration(minutes: 10),
  }) : _client = client ?? http.Client();

  final http.Client _client;

  /// Central Alexandria. Change these to support another city later.
  final double centerLatitude;
  final double centerLongitude;

  /// How far around the centre to look. The API allows at most 10 km.
  final int radiusMeters;

  /// Hard cap on the answer.
  final int limit;

  final int thumbnailSize;
  final Duration requestTimeout;
  final Duration cacheDuration;

  static const String endpoint = 'https://en.wikipedia.org/w/api.php';

  final Map<String, _CacheEntry> _cache = <String, _CacheEntry>{};
  List<Place> _lastSuccessful = <Place>[];
  DateTime? _lastSuccessfulAt;

  List<Place> get lastSuccessfulPlaces => List<Place>.unmodifiable(_lastSuccessful);

  DateTime? get lastSuccessfulAt => _lastSuccessfulAt;

  bool get hasSavedPlaces => _lastSuccessful.isNotEmpty;

  /// Loads nearby places, or the cached answer when the same request was made
  /// less than [cacheDuration] ago.
  Future<List<Place>> fetchPlaces({
    PlaceCategory? category,
    String search = '',
    bool forceRefresh = false,
  }) async {
    final String key = '${category?.name ?? 'all'}|${search.trim().toLowerCase()}';

    if (!forceRefresh) {
      final _CacheEntry? cached = _cache[key];
      if (cached != null && !cached.isExpired(cacheDuration)) {
        return cached.places;
      }
    }

    final String body = await _request();
    final List<Place> places = parseResponse(
      body,
      search: search,
      category: category,
    );

    _cache[key] = _CacheEntry(places, DateTime.now());
    if (places.isNotEmpty) {
      _lastSuccessful = places;
      _lastSuccessfulAt = DateTime.now();
    }
    return places;
  }

  void clearCache() {
    _cache.clear();
  }

  /// The request this app sends. Public so a test can check it without the
  /// network.
  Uri buildUri() {
    return Uri.parse(endpoint).replace(
      queryParameters: <String, String>{
        'action': 'query',
        'format': 'json',
        'generator': 'geosearch',
        'ggscoord': '$centerLatitude|$centerLongitude',
        'ggsradius': '$radiusMeters',
        'ggslimit': '$limit',
        'ggsnamespace': '0',
        'prop': 'coordinates|pageimages|extracts',
        'exintro': '1',
        'explaintext': '1',
        'exchars': '220',
        'piprop': 'thumbnail',
        'pithumbsize': '$thumbnailSize',
        'origin': '*',
      },
    );
  }

  /// Turns the JSON text that Wikipedia returns into a list of [Place].
  ///
  /// Pages without coordinates are dropped, the search text is applied to the
  /// name and the description, and the list is ordered by distance from the
  /// centre, nearest first.
  List<Place> parseResponse(
    String responseBody, {
    String search = '',
    PlaceCategory? category,
  }) {
    final Object? decoded;
    try {
      decoded = jsonDecode(responseBody);
    } on FormatException {
      throw const WikipediaPlacesException('Wikipedia did not answer');
    }

    if (decoded is! Map<String, dynamic>) {
      throw const WikipediaPlacesException('Wikipedia did not answer');
    }

    final Object? query = decoded['query'];
    if (query is! Map<String, dynamic>) {
      // A valid answer with no nearby pages has no "query" object at all.
      return <Place>[];
    }

    final Object? pages = query['pages'];
    if (pages is! Map<String, dynamic>) {
      return <Place>[];
    }

    final List<Place> places = pages.values
        .whereType<Map<String, dynamic>>()
        .map(Place.tryFromWikipediaPage)
        .whereType<Place>()
        .toList();

    final String needle = search.trim().toLowerCase();
    Iterable<Place> filtered = places;
    if (needle.isNotEmpty) {
      filtered = filtered.where(
        (Place place) =>
            place.name.toLowerCase().contains(needle) ||
            (place.summary ?? '').toLowerCase().contains(needle),
      );
    }
    if (category != null) {
      filtered = filtered.where((Place place) => place.category == category);
    }

    final List<Place> result = filtered.toList()
      ..sort((Place a, Place b) => _distance(a).compareTo(_distance(b)));
    return result;
  }

  /// Sends the request once. A non-200 answer, a timeout, or a body that is not
  /// JSON all count as "Wikipedia did not answer".
  Future<String> _request() async {
    try {
      final http.Response response = await _client
          .get(
            buildUri(),
            headers: const <String, String>{
              'User-Agent': 'EchoSpot/1.0 (Flutter university project)',
              'Accept': 'application/json',
            },
          )
          .timeout(requestTimeout);

      if (response.statusCode != 200) {
        throw const WikipediaPlacesException('Wikipedia did not answer');
      }
      final String body = response.body.trimLeft();
      if (!body.startsWith('{')) {
        throw const WikipediaPlacesException('Wikipedia did not answer');
      }
      return response.body;
    } on TimeoutException {
      throw const WikipediaPlacesException('Wikipedia took too long to answer');
    } on WikipediaPlacesException {
      rethrow;
    } on Exception {
      throw const WikipediaPlacesException(
        'Wikipedia could not be reached from this network',
      );
    }
  }

  double _distance(Place place) {
    final double dLat = place.latitude - centerLatitude;
    final double dLon = place.longitude - centerLongitude;
    return dLat * dLat + dLon * dLon;
  }
}

class _CacheEntry {
  const _CacheEntry(this.places, this.savedAt);

  final List<Place> places;
  final DateTime savedAt;

  bool isExpired(Duration duration) =>
      DateTime.now().difference(savedAt) > duration;
}
