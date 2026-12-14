/// The kind of place EchoSpot shows on the Discover screen.
enum PlaceCategory {
  historic('Historical'),
  park('Parks'),
  restaurant('Food & drink'),
  attraction('Attractions'),
  other('Other');

  const PlaceCategory(this.label);

  /// Text shown in the filter chips.
  final String label;
}

/// One real world place, either built from an Overpass answer or read back
/// from the local cache with [Place.fromJson].
class Place {
  const Place({
    required this.id,
    required this.name,
    required this.category,
    required this.latitude,
    required this.longitude,
    this.tags = const <String, String>{},
  });

  /// Example: `node-123456789`.
  final String id;
  final String name;
  final PlaceCategory category;
  final double latitude;
  final double longitude;

  /// The raw OpenStreetMap tags, kept so the details screen can show the
  /// official information later.
  final Map<String, String> tags;

  /// Example: `31.20010, 29.91870`.
  String get coordinates =>
      '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}';

  /// A short piece of official information, if OpenStreetMap has one.
  String? get officialInfo {
    const List<String> keys = <String>[
      'description',
      'wikipedia:en',
      'tourism',
      'historic',
      'amenity',
      'leisure',
    ];
    for (final String key in keys) {
      final String? value = tags[key];
      if (value != null && value.trim().isNotEmpty) {
        return value;
      }
    }
    return null;
  }

  /// Builds a [Place] from one element of an Overpass answer.
  ///
  /// Returns null when the element has no name or no coordinates, because a
  /// place without a name is useless in a list.
  static Place? tryFromOverpassElement(Map<String, dynamic> element) {
    final Map<String, String> tags = _readTags(element['tags']);
    final String name = (tags['name'] ?? '').trim();
    if (name.isEmpty) {
      return null;
    }

    final Object? center = element['center'];
    final double? latitude = _readNumber(
      element['lat'] ?? (center is Map<String, dynamic> ? center['lat'] : null),
    );
    final double? longitude = _readNumber(
      element['lon'] ?? (center is Map<String, dynamic> ? center['lon'] : null),
    );
    if (latitude == null || longitude == null) {
      return null;
    }

    final Object? type = element['type'];
    final Object? id = element['id'];
    return Place(
      id: '${type ?? 'place'}-${id ?? name.hashCode}',
      name: name,
      category: detectCategory(tags),
      latitude: latitude,
      longitude: longitude,
      tags: tags,
    );
  }

  /// Reads a [Place] that was saved by [toJson].
  factory Place.fromJson(Map<String, dynamic> json) {
    return Place(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      category: _categoryFromName(json['category'] as String?),
      latitude: _readNumber(json['latitude']) ?? 0,
      longitude: _readNumber(json['longitude']) ?? 0,
      tags: _readTags(json['tags']),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'category': category.name,
      'latitude': latitude,
      'longitude': longitude,
      'tags': tags,
    };
  }

  /// Guesses the category from the OpenStreetMap tags.
  static PlaceCategory detectCategory(Map<String, String> tags) {
    if (tags.containsKey('historic')) {
      return PlaceCategory.historic;
    }

    const List<String> attractions = <String>[
      'attraction',
      'museum',
      'viewpoint',
      'artwork',
      'gallery',
    ];
    if (attractions.contains(tags['tourism'])) {
      return PlaceCategory.attraction;
    }

    const List<String> parks = <String>['park', 'garden', 'nature_reserve'];
    if (parks.contains(tags['leisure'])) {
      return PlaceCategory.park;
    }

    const List<String> food = <String>[
      'restaurant',
      'cafe',
      'fast_food',
      'food_court',
    ];
    if (food.contains(tags['amenity'])) {
      return PlaceCategory.restaurant;
    }

    if (tags['landuse'] == 'grass' || tags['landuse'] == 'forest') {
      return PlaceCategory.park;
    }

    return PlaceCategory.other;
  }

  static PlaceCategory _categoryFromName(String? name) {
    for (final PlaceCategory category in PlaceCategory.values) {
      if (category.name == name) {
        return category;
      }
    }
    return PlaceCategory.other;
  }

  static Map<String, String> _readTags(Object? value) {
    if (value is! Map<String, dynamic>) {
      return const <String, String>{};
    }
    return value.map<String, String>(
      (String key, dynamic tagValue) => MapEntry<String, String>(
        key,
        tagValue?.toString() ?? '',
      ),
    );
  }

  static double? _readNumber(Object? value) {
    if (value is num) {
      return value.toDouble();
    }
    if (value is String) {
      return double.tryParse(value);
    }
    return null;
  }

  @override
  String toString() => 'Place($id, $name, ${category.name})';
}
