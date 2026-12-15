/// Where the places on screen came from, so the screens can credit the right
/// source.
enum PlaceSource {
  /// The Overpass API, which reads OpenStreetMap data.
  overpass('OpenStreetMap'),

  /// The MediaWiki GeoSearch API, which reads Wikipedia articles near a point.
  wikipedia('Wikipedia'),

  /// Nominatim, the OpenStreetMap search service, used for name searches.
  nominatim('OpenStreetMap');

  const PlaceSource(this.label);

  /// Text shown in the credit line.
  final String label;
}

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

/// One real world place, built from an Overpass answer or a Wikipedia
/// GeoSearch answer, and read back from the local cache with [Place.fromJson].
class Place {
  const Place({
    required this.id,
    required this.name,
    required this.category,
    required this.latitude,
    required this.longitude,
    this.tags = const <String, String>{},
    this.source = PlaceSource.overpass,
    this.summary,
    this.imageUrl,
    this.articleTitle,
  });

  /// Example: `node-123456789` or `wikipedia-1234`.
  final String id;
  final String name;
  final PlaceCategory category;
  final double latitude;
  final double longitude;

  /// The raw OpenStreetMap tags, kept so the details screen can show the
  /// official information later. Wikipedia places carry a small `source` tag
  /// instead, which is all they need.
  final Map<String, String> tags;

  /// Which service found this place.
  final PlaceSource source;

  /// A short description in plain words, when the source has one. Wikipedia
  /// articles always have one; OpenStreetMap only sometimes does.
  final String? summary;

  /// A free thumbnail of the place, when the source already knows one. This
  /// saves the photo service a second search.
  final String? imageUrl;

  /// The Wikipedia article this place came from, used for the credit line.
  final String? articleTitle;

  /// Example: `31.20010, 29.91870`.
  String get coordinates =>
      '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}';

  /// A short piece of official information, if the source has one.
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
    final String? description = tags['description'];
    return Place(
      id: '${type ?? 'place'}-${id ?? name.hashCode}',
      name: name,
      category: detectCategory(tags),
      latitude: latitude,
      longitude: longitude,
      tags: tags,
      source: PlaceSource.overpass,
      summary: description == null || description.trim().isEmpty
          ? null
          : description.trim(),
    );
  }

  /// Builds a [Place] from one page of a MediaWiki GeoSearch answer.
  ///
  /// Returns null when the page has no title or no coordinates. The category
  /// is guessed from the title and the short extract, because Wikipedia does
  /// not label places the way OpenStreetMap does.
  static Place? tryFromWikipediaPage(Map<String, dynamic> page) {
    final String title = (page['title'] as String? ?? '').trim();
    if (title.isEmpty) {
      return null;
    }

    final Object? coordinates = page['coordinates'];
    if (coordinates is! List<dynamic> || coordinates.isEmpty) {
      return null;
    }
    final Object? first = coordinates.first;
    if (first is! Map<String, dynamic>) {
      return null;
    }
    final double? latitude = _readNumber(first['lat']);
    final double? longitude = _readNumber(first['lon']);
    if (latitude == null || longitude == null) {
      return null;
    }

    final String extract = _collapse((page['extract'] as String? ?? '').trim());
    final Object? thumbnail = page['thumbnail'];
    final Object? thumbnailSource = thumbnail is Map<String, dynamic>
        ? thumbnail['source']
        : null;

    return Place(
      id: 'wikipedia-${page['pageid'] ?? title.hashCode}',
      name: title,
      category: detectCategoryFromText('$title $extract'),
      latitude: latitude,
      longitude: longitude,
      tags: <String, String>{'source': 'wikipedia'},
      source: PlaceSource.wikipedia,
      summary: extract.isEmpty ? null : extract,
      imageUrl: thumbnailSource is String && thumbnailSource.trim().isNotEmpty
          ? thumbnailSource.trim()
          : null,
      articleTitle: title,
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
      source: _sourceFromName(json['source'] as String?),
      summary: json['summary'] as String?,
      imageUrl: json['imageUrl'] as String?,
      articleTitle: json['articleTitle'] as String?,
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
      'source': source.name,
      'summary': summary,
      'imageUrl': imageUrl,
      'articleTitle': articleTitle,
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

  /// Guesses the category from a Wikipedia title and extract.
  ///
  /// Wikipedia has no category field for places, so a handful of keywords in
  /// the words the article opens with is the honest way to do it. A place that
  /// matches nothing stays [PlaceCategory.other] and keeps its photo and
  /// description.
  static PlaceCategory detectCategoryFromText(String text) {
    final String lower = text.toLowerCase();
    bool hasAny(List<String> words) => words.any(
      (String word) => RegExp('\\b$word').hasMatch(lower),
    );

    // Strong words first, so "Graeco-Roman Museum" is an attraction and not a
    // historic site just because its article says "archaeological museum".
    if (hasAny(const <String>[
      'citadel',
      'fort',
      'fortress',
      'castle',
      'ruins',
      'monument',
      'mosque',
      'church',
      'cathedral',
      'temple',
      'synagogue',
      'necropolis',
      'catacomb',
      'obelisk',
      'tomb',
      'palace',
      'amphitheatre',
      'amphitheater',
    ])) {
      return PlaceCategory.historic;
    }

    if (hasAny(const <String>['park', 'garden', 'gardens', 'beach', 'corniche'])) {
      return PlaceCategory.park;
    }

    if (hasAny(const <String>[
      'museum',
      'library',
      'theatre',
      'theater',
      'stadium',
      'gallery',
      'aquarium',
      'zoo',
      'tower',
      'lighthouse',
      'square',
      'statue',
      'memorial',
    ])) {
      return PlaceCategory.attraction;
    }

    if (hasAny(const <String>['restaurant', 'cafe', 'café', 'coffee', 'bakery', 'bistro'])) {
      return PlaceCategory.restaurant;
    }

    // Weaker words last: they are the ones an article uses in passing.
    if (hasAny(const <String>['ancient', 'historic', 'archaeolog'])) {
      return PlaceCategory.historic;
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

  static PlaceSource _sourceFromName(String? name) {
    for (final PlaceSource source in PlaceSource.values) {
      if (source.name == name) {
        return source;
      }
    }
    return PlaceSource.overpass;
  }

  static String _collapse(String text) => text.replaceAll(RegExp(r'\s+'), ' ');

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
  String toString() => 'Place($id, $name, ${category.name}, ${source.name})';
}
