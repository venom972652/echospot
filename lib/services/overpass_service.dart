import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/place.dart';

/// A friendly error for anything that goes wrong while talking to Overpass,
/// so the screens can show [message] directly to the user.
class OverpassException implements Exception {
  const OverpassException(this.message, {this.isBusy = false});

  final String message;

  /// True when the server answered but was too busy, which is not the user's
  /// connection and should say so.
  final bool isBusy;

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
    this.requestTimeout = const Duration(seconds: 10),
    this.cacheDuration = const Duration(minutes: 10),
    this.retryDelays = const <Duration>[
      Duration(seconds: 1),
      Duration(seconds: 2),
    ],
  }) : _client = client ?? http.Client();

  final http.Client _client;

  /// How long a single request may take before it is treated as failed.
  final Duration requestTimeout;

  /// How long a cached answer is used before asking Overpass again.
  final Duration cacheDuration;

  /// The pause before each retry, growing each time. Tests pass zero.
  final List<Duration> retryDelays;

  /// The public Overpass mirrors, in the order they are tried.
  ///
  /// A mirror is tried once with a short timeout, then the next one is tried,
  /// so a busy server cannot hold the screen for long.
  ///
  /// overpass-api.de is deliberately last: on 15 December 2026 it answered 502
  /// on every probe from the build machine while the two community mirrors
  /// answered at least at the HTTP level. Neither of them returned JSON that
  /// day (both answered 200 with an HTML status page), which the service counts
  /// as a failed attempt, so in practice Wikipedia carries the Discover list.
  /// The mirrors stay in the list because they are the only source of the
  /// OpenStreetMap tags, and they do come back.
  static const List<String> endpoints = <String>[
    'https://overpass.kumi.systems/api/interpreter',
    'https://overpass.private.coffee/api/interpreter',
    'https://overpass-api.de/api/interpreter',
  ];

  /// How many times each mirror is tried before moving to the next one.
  static const int attemptsPerEndpoint = 1;

  /// Central Alexandria, not the whole governorate: a smaller box is a much
  /// cheaper query and far less likely to be refused when the server is busy.
  /// Change these four numbers to support another city later.
  static const double south = 31.15;
  static const double west = 29.85;
  static const double north = 31.30;
  static const double east = 30.05;

  /// Hard cap on the answer, so a dense area cannot produce a huge response.
  static const int maxResults = 40;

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

  /// Sends the query, retrying with a growing pause when the server is busy.
  ///
  /// A 429, any 5xx, or a 200 whose body is not JSON all count as "busy", and
  /// are reported as the server being busy rather than as the user's network.
  Future<String> _request(String query) async {
    _Failure? failure;
    int pauseIndex = 0;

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
            final String body = response.body.trimLeft();
            if (body.startsWith('{')) {
              return response.body;
            }
            // A busy or broken server can answer 200 with an HTML error page.
            failure = const _Failure(busy: true);
          } else if (response.statusCode == 429 ||
              response.statusCode >= 500) {
            failure = const _Failure(busy: true);
          } else {
            failure = const _Failure();
          }
        } on TimeoutException {
          failure = const _Failure(busy: true, timedOut: true);
        } on http.ClientException {
          failure = const _Failure(network: true);
        } on Exception {
          failure = const _Failure();
        }

        if (pauseIndex < retryDelays.length) {
          await Future<void>.delayed(retryDelays[pauseIndex]);
          pauseIndex++;
        }
      }
    }

    if (failure != null && failure.network) {
      throw const OverpassException(
        'No internet connection. Check your network and tap Retry.',
      );
    }
    if (failure != null && failure.timedOut) {
      throw const OverpassException(
        'The places service took too long to answer. Tap Retry in a moment.',
        isBusy: true,
      );
    }
    if (failure != null && failure.busy) {
      throw const OverpassException(
        'The places service is busy right now. Tap Retry in a moment.',
        isBusy: true,
      );
    }
    throw const OverpassException(
      'The places service could not answer. Tap Retry in a moment.',
      isBusy: true,
    );
  }

  List<String> _filtersFor(PlaceCategory? category) {
    // One filter per line is one query clause, so the lists are kept short on
    // purpose: four clauses for "All", and two or three for one category.
    const List<String> historic = <String>['["historic"]'];
    const List<String> parks = <String>[
      '["leisure"="park"]',
      '["leisure"="garden"]',
    ];
    const List<String> food = <String>[
      '["amenity"="restaurant"]',
      '["amenity"="cafe"]',
    ];
    const List<String> attractions = <String>[
      '["tourism"="attraction"]',
      '["tourism"="museum"]',
    ];

    switch (category) {
      case null:
        // One clause from each category, so "All" is four clauses and not the
        // eleven it used to be.
        return <String>[historic.first, parks.first, food.first, attractions.first];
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

/// What went wrong on the last try, so the message can be specific.
class _Failure {
  const _Failure({this.busy = false, this.timedOut = false, this.network = false});

  final bool busy;
  final bool timedOut;
  final bool network;
}
