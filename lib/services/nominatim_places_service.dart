import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/place.dart';

/// A short reason why Nominatim could not answer.
class NominatimPlacesException implements Exception {
  const NominatimPlacesException(this.reason);

  final String reason;

  @override
  String toString() => reason;
}

/// Searches real places by name with Nominatim, the OpenStreetMap search
/// service.
///
/// Wikipedia's GeoSearch is good at "what is notable around me" but it cannot
/// find a specific restaurant by name. Nominatim can, so the search box uses it
/// when the Wikipedia list has no match. The search is limited to a box around
/// Alexandria and to Egypt, and the app sends its own User-Agent, which is what
/// Nominatim's usage policy asks for.
class NominatimPlacesService {
  NominatimPlacesService({
    http.Client? client,
    this.south = 31.15,
    this.west = 29.85,
    this.north = 31.30,
    this.east = 30.05,
    this.limit = 15,
    this.requestTimeout = const Duration(seconds: 10),
  }) : _client = client ?? http.Client();

  final http.Client _client;

  /// The same central Alexandria box the Overpass query uses.
  final double south;
  final double west;
  final double north;
  final double east;

  final int limit;
  final Duration requestTimeout;

  static const String endpoint = 'https://nominatim.openstreetmap.org/search';

  /// The request this app sends. Public so a test can check it.
  Uri buildUri(String search) {
    return Uri.parse(endpoint).replace(
      queryParameters: <String, String>{
        'format': 'jsonv2',
        'q': search.trim(),
        'limit': '$limit',
        'bounded': '1',
        'viewbox': '$west,$north,$east,$south',
        'countrycodes': 'eg',
        'accept-language': 'en',
        'addressdetails': '0',
      },
    );
  }

  /// Finds places whose name matches [search].
  ///
  /// Throws a [NominatimPlacesException] when Nominatim cannot answer.
  Future<List<Place>> search(String search) async {
    final String text = search.trim();
    if (text.isEmpty) {
      return <Place>[];
    }

    final http.Response response;
    try {
      response = await _client
          .get(
            buildUri(text),
            headers: const <String, String>{
              'User-Agent': 'EchoSpot/1.0 (Flutter university project)',
              'Accept': 'application/json',
            },
          )
          .timeout(requestTimeout);
    } on TimeoutException {
      throw const NominatimPlacesException('Nominatim took too long to answer');
    } on Exception {
      throw const NominatimPlacesException(
        'Nominatim could not be reached from this network',
      );
    }

    if (response.statusCode != 200) {
      throw const NominatimPlacesException('Nominatim did not answer');
    }
    return parseResponse(response.body);
  }

  /// Turns the JSON array Nominatim returns into a list of [Place].
  List<Place> parseResponse(String body) {
    final Object? decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      throw const NominatimPlacesException('Nominatim did not answer');
    }
    if (decoded is! List<dynamic>) {
      throw const NominatimPlacesException('Nominatim did not answer');
    }

    final List<Place> places = <Place>[];
    for (final Object? item in decoded) {
      if (item is! Map<String, dynamic>) {
        continue;
      }
      final Place? place = _placeFrom(item);
      if (place != null) {
        places.add(place);
      }
    }
    return places;
  }

  Place? _placeFrom(Map<String, dynamic> item) {
    final double? latitude = double.tryParse('${item['lat'] ?? ''}');
    final double? longitude = double.tryParse('${item['lon'] ?? ''}');
    if (latitude == null || longitude == null) {
      return null;
    }

    final String displayName = (item['display_name'] as String? ?? '').trim();
    final String rawName = (item['name'] as String? ?? '').trim();
    final String name = rawName.isNotEmpty
        ? rawName
        : displayName.split(',').first.trim();
    if (name.isEmpty) {
      return null;
    }

    final String type = (item['type'] as String? ?? '').trim();
    final String category = (item['category'] as String? ?? '').trim();
    return Place(
      id: 'nominatim-${item['place_id'] ?? name.hashCode}',
      name: name,
      category: _categoryFor(type: type, category: category, name: displayName),
      latitude: latitude,
      longitude: longitude,
      tags: <String, String>{
        'source': 'nominatim',
        if (type.isNotEmpty) 'type': type,
      },
      source: PlaceSource.nominatim,
      summary: displayName.isEmpty ? null : displayName,
    );
  }

  PlaceCategory _categoryFor({
    required String type,
    required String category,
    required String name,
  }) {
    switch (type) {
      case 'park':
      case 'garden':
      case 'beach':
      case 'nature_reserve':
        return PlaceCategory.park;
      case 'restaurant':
      case 'cafe':
      case 'fast_food':
      case 'bar':
      case 'bakery':
        return PlaceCategory.restaurant;
      case 'museum':
      case 'attraction':
      case 'viewpoint':
      case 'gallery':
      case 'theatre':
      case 'stadium':
        return PlaceCategory.attraction;
      case 'castle':
      case 'fort':
      case 'monument':
      case 'ruins':
      case 'archaeological_site':
      case 'place_of_worship':
      case 'mosque':
      case 'church':
      case 'memorial':
        return PlaceCategory.historic;
    }
    // Anything else: guess from the words in the name.
    return Place.detectCategoryFromText('$name $type');
  }
}
