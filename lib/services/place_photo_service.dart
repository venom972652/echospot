import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/place.dart';
import '../models/place_photo.dart';

/// Looks up a free photo for a place.
///
/// Wikipedia is used because it needs no API key and no billing account: the
/// place name plus the city is searched, and the thumbnail of the best match
/// comes back with the article title for the credit line.
abstract class PlacePhotoService {
  /// Returns null when there is no photo, which is a normal answer: the card
  /// then shows its coloured placeholder.
  Future<PlacePhoto?> photoFor(Place place);
}

/// Wikipedia / Wikimedia implementation. Keyless and free.
class WikipediaPlacePhotoService implements PlacePhotoService {
  WikipediaPlacePhotoService({
    http.Client? client,
    this.city = 'Alexandria',
    this.thumbnailSize = 480,
    this.timeout = const Duration(seconds: 10),
  }) : _client = client ?? http.Client();

  final http.Client _client;

  /// Added to the search text so "Montazah Park" finds the Alexandria one.
  final String city;
  final int thumbnailSize;
  final Duration timeout;

  static const String endpoint = 'https://en.wikipedia.org/w/api.php';

  final Map<String, PlacePhoto?> _cache = <String, PlacePhoto?>{};

  @override
  Future<PlacePhoto?> photoFor(Place place) async {
    final String key = place.name.trim().toLowerCase();
    if (_cache.containsKey(key)) {
      return _cache[key];
    }

    try {
      final PlacePhoto? photo = await _fetch(place.name);
      // Even a miss is cached, so a place with no photo is not searched again
      // every time the list rebuilds.
      _cache[key] = photo;
      return photo;
    } on Exception {
      // Photos are decoration: a failure must never break the screen.
      return null;
    }
  }

  Future<PlacePhoto?> _fetch(String placeName) async {
    final Uri uri = Uri.parse(endpoint).replace(
      queryParameters: <String, String>{
        'action': 'query',
        'format': 'json',
        'generator': 'search',
        'gsrsearch': '$placeName $city',
        'gsrlimit': '1',
        'gsrnamespace': '0',
        'prop': 'pageimages',
        'piprop': 'thumbnail|name',
        'pithumbsize': '$thumbnailSize',
        'origin': '*',
      },
    );

    final http.Response response = await _client
        .get(
          uri,
          headers: const <String, String>{
            'User-Agent': 'EchoSpot/1.0 (Flutter university project)',
            'Accept': 'application/json',
          },
        )
        .timeout(timeout);

    if (response.statusCode != 200) {
      return null;
    }

    return parseResponse(response.body);
  }

  /// Turns the Wikipedia answer into a photo, or null when the answer has no
  /// thumbnail. Public so it can be tested without the network.
  static PlacePhoto? parseResponse(String body) {
    final Object? decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      return null;
    }
    if (decoded is! Map<String, dynamic>) {
      return null;
    }

    final Object? query = decoded['query'];
    if (query is! Map<String, dynamic>) {
      return null;
    }
    final Object? pages = query['pages'];
    if (pages is! Map<String, dynamic> || pages.isEmpty) {
      return null;
    }

    for (final Object? page in pages.values) {
      if (page is! Map<String, dynamic>) {
        continue;
      }
      final Object? thumbnail = page['thumbnail'];
      if (thumbnail is! Map<String, dynamic>) {
        continue;
      }
      final Object? source = thumbnail['source'];
      if (source is! String || source.isEmpty) {
        continue;
      }
      return PlacePhoto(
        url: source,
        articleTitle: page['title'] as String? ?? 'Wikipedia',
      );
    }
    return null;
  }
}

/// A stand-in for tests and for a build with no network.
class InMemoryPlacePhotoService implements PlacePhotoService {
  InMemoryPlacePhotoService({this.photos = const <String, PlacePhoto>{}});

  final Map<String, PlacePhoto> photos;

  @override
  Future<PlacePhoto?> photoFor(Place place) async => photos[place.name];
}
