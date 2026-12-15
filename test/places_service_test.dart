import 'package:echospot/models/place.dart';
import 'package:echospot/providers/discover_provider.dart';
import 'package:echospot/services/nominatim_places_service.dart';
import 'package:echospot/services/overpass_service.dart';
import 'package:echospot/services/places_service.dart';
import 'package:echospot/services/wikipedia_places_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const String _overpassJson = '''
{"elements":[{"type":"node","id":1,"lat":31.2,"lon":29.9,
"tags":{"name":"Qaitbay Citadel","historic":"castle"}}]}
''';

const String _wikipediaJson = '''
{"query":{"pages":{
 "101":{"pageid":101,"title":"Citadel of Qaitbay",
  "coordinates":[{"lat":31.2139,"lon":29.8853}],
  "thumbnail":{"source":"https://upload.wikimedia.org/qaitbay.jpg"},
  "extract":"The Citadel of Qaitbay is a 15th-century defensive fortress in Alexandria, Egypt."},
 "102":{"pageid":102,"title":"Graeco-Roman Museum",
  "coordinates":[{"lat":31.1993,"lon":29.9069}],
  "extract":"The Graeco-Roman Museum is an archaeological museum in Alexandria."},
 "103":{"pageid":103,"title":"Shallalat Gardens",
  "coordinates":[{"lat":31.2031,"lon":29.9139}],
  "extract":"Shallalat Gardens is an ancient garden in Alexandria."}
}}}
''';

const String _nominatimJson = '''
[{"place_id":55,"lat":"31.2136787","lon":"29.8854132",
  "type":"attraction","category":"tourism","name":"Citadel of Qaitbay",
  "display_name":"Citadel of Qaitbay, Qaitbay Citadel Street, Alexandria, Egypt"},
 {"place_id":56,"lat":"31.2000","lon":"29.9000",
  "type":"cafe","category":"amenity","name":"Elite Cafe",
  "display_name":"Elite Cafe, Alexandria, Egypt"}]
''';

const String _wikipediaEmpty = '{"batchcomplete":""}';

/// Routes each request by host, so one mock client can stand in for Wikipedia,
/// Nominatim and the Overpass mirrors at the same time.
http.Client _client({
  int wikipediaStatus = 200,
  String wikipediaBody = _wikipediaJson,
  int nominatimStatus = 200,
  String nominatimBody = _nominatimJson,
  int overpassStatus = 502,
  String overpassBody = _overpassJson,
}) {
  return MockClient((http.Request request) async {
    final String host = request.url.host;
    if (host.contains('wikipedia')) {
      return http.Response(wikipediaBody, wikipediaStatus);
    }
    if (host.contains('nominatim')) {
      return http.Response(nominatimBody, nominatimStatus);
    }
    return http.Response(overpassBody, overpassStatus);
  });
}

PlacesService _service(http.Client client) {
  return PlacesService(
    wikipedia: WikipediaPlacesService(client: client),
    nominatim: NominatimPlacesService(client: client),
    overpass: OverpassService(
      client: client,
      // No real waiting inside tests.
      retryDelays: const <Duration>[Duration.zero, Duration.zero],
    ),
  );
}

void main() {
  group('PlacesService source order', () {
    test('Wikipedia answers first, so no other source is touched', () async {
      int overpassCalls = 0;
      final http.Client client = MockClient((http.Request request) async {
        if (request.url.host.contains('wikipedia')) {
          return http.Response(_wikipediaJson, 200);
        }
        overpassCalls++;
        return http.Response(_overpassJson, 200);
      });

      final PlacesResult result = await _service(client).fetchPlaces();

      expect(result.source, PlaceSource.wikipedia);
      expect(result.isFallback, isFalse);
      expect(result.fallbackNote, isNull);
      expect(result.places.length, 3);
      expect(overpassCalls, 0);
    });

    test('Wikipedia failing falls through to the Overpass mirrors', () async {
      final PlacesResult result = await _service(
        _client(wikipediaStatus: 500, overpassStatus: 200),
      ).fetchPlaces();

      expect(result.source, PlaceSource.overpass);
      expect(result.isFallback, isTrue);
      expect(result.fallbackNote, contains('come from OpenStreetMap'));
      expect(result.places.single.name, 'Qaitbay Citadel');
      expect(result.places.single.source, PlaceSource.overpass);
    });

    test('a 502 from the first mirror is followed by the next mirror', () async {
      final List<String> hosts = <String>[];
      final http.Client client = MockClient((http.Request request) async {
        hosts.add(request.url.host);
        if (request.url.host.contains('wikipedia')) {
          return http.Response('nope', 503);
        }
        if (hosts.where((String host) => host.contains('overpass')).length == 1) {
          return http.Response('502 Gateway Timeout', 502);
        }
        return http.Response(_overpassJson, 200);
      });

      final PlacesResult result = await _service(client).fetchPlaces();

      expect(result.source, PlaceSource.overpass);
      expect(result.places, isNotEmpty);
      expect(hosts, contains('overpass.kumi.systems'));
      expect(hosts, contains('overpass.private.coffee'));
      expect(
        hosts.indexOf('overpass.kumi.systems'),
        lessThan(hosts.indexOf('overpass.private.coffee')),
      );
    });

    test('all mirrors failing with Wikipedia down throws, and says both',
        () async {
      final PlacesService service = _service(
        _client(wikipediaStatus: 502, overpassStatus: 502),
      );

      await expectLater(
        service.fetchPlaces(),
        throwsA(
          isA<PlacesException>().having(
            (PlacesException error) => error.message,
            'message',
            allOf(
              contains('Could not load places'),
              contains('Wikipedia'),
              contains('OpenStreetMap'),
            ),
          ),
        ),
      );
      expect(service.hasSavedPlaces, isFalse);
    });

    test('Wikipedia answering with no nearby pages is an empty list, not an error',
        () async {
      final PlacesService service = _service(
        _client(wikipediaBody: _wikipediaEmpty, overpassStatus: 502),
      );

      final PlacesResult result = await service.fetchPlaces();

      expect(result.places, isEmpty);
      expect(result.source, PlaceSource.wikipedia);
    });
  });

  group('Search', () {
    test('a name Wikipedia does not list is searched with Nominatim', () async {
      final PlacesResult result = await _service(
        _client(),
      ).fetchPlaces(search: 'Elite Cafe');

      expect(result.source, PlaceSource.nominatim);
      final Place cafe = result.places.firstWhere(
        (Place place) => place.name == 'Elite Cafe',
      );
      expect(cafe.category, PlaceCategory.restaurant);
      expect(result.fallbackNote, contains('Wikipedia had nothing named'));
    });

    test('a Wikipedia match is used before Nominatim', () async {
      final PlacesResult result = await _service(
        _client(),
      ).fetchPlaces(search: 'museum');

      expect(result.source, PlaceSource.wikipedia);
      expect(result.places.single.name, 'Graeco-Roman Museum');
    });

    test('a category with nothing in it is an empty list, not an error', () async {
      final PlacesResult result = await _service(
        _client(),
      ).fetchPlaces(category: PlaceCategory.restaurant);

      expect(result.places, isEmpty);
      expect(result.source, PlaceSource.wikipedia);
    });
  });

  group('DiscoverProvider', () {
    test('shows the source note when Wikipedia did not answer', () async {
      final DiscoverProvider provider = DiscoverProvider(
        service: _service(_client(wikipediaStatus: 500, overpassStatus: 200)),
      );

      await provider.load();

      expect(provider.places, isNotEmpty);
      expect(provider.isFromFallback, isTrue);
      expect(provider.source, PlaceSource.overpass);
      expect(provider.fallbackNote, isNotNull);
      expect(provider.errorMessage, isNull);
    });

    test('shows the error state when every source fails', () async {
      final DiscoverProvider provider = DiscoverProvider(
        service: _service(_client(wikipediaStatus: 502, overpassStatus: 502)),
      );

      await provider.load();

      expect(provider.places, isEmpty);
      expect(provider.hasPlaces, isFalse);
      expect(provider.errorMessage, contains('Could not load places'));
      expect(provider.isLoading, isFalse);
    });
  });

  group('Wikipedia places', () {
    test('a page becomes a Place with photo, summary and category', () {
      final WikipediaPlacesService service = WikipediaPlacesService(
        client: MockClient((_) async => http.Response(_wikipediaJson, 200)),
      );

      final List<Place> places = service.parseResponse(_wikipediaJson);

      expect(places.length, 3);
      final Place citadel = places.firstWhere(
        (Place place) => place.name == 'Citadel of Qaitbay',
      );
      expect(citadel.source, PlaceSource.wikipedia);
      expect(citadel.category, PlaceCategory.historic);
      expect(citadel.imageUrl, 'https://upload.wikimedia.org/qaitbay.jpg');
      expect(citadel.summary, contains('15th-century'));
      expect(citadel.articleTitle, 'Citadel of Qaitbay');
      expect(citadel.latitude, closeTo(31.2139, 0.0001));

      final Place museum = places.firstWhere(
        (Place place) => place.name == 'Graeco-Roman Museum',
      );
      expect(museum.category, PlaceCategory.attraction);
      expect(museum.imageUrl, isNull);

      final Place gardens = places.firstWhere(
        (Place place) => place.name == 'Shallalat Gardens',
      );
      expect(gardens.category, PlaceCategory.park);
    });

    test('the list is nearest first and the category filter applies', () {
      final WikipediaPlacesService service = WikipediaPlacesService(
        client: MockClient((_) async => http.Response(_wikipediaJson, 200)),
      );

      final List<Place> places = service.parseResponse(_wikipediaJson);
      // Shallalat Gardens is the closest of the three to the centre.
      expect(places.first.name, 'Shallalat Gardens');

      final List<Place> parks = service.parseResponse(
        _wikipediaJson,
        category: PlaceCategory.park,
      );
      expect(parks.single.name, 'Shallalat Gardens');
    });

    test('the request asks for geosearch around central Alexandria', () {
      final WikipediaPlacesService service = WikipediaPlacesService(
        client: MockClient((_) async => http.Response(_wikipediaJson, 200)),
      );

      final Uri uri = service.buildUri();
      expect(uri.host, 'en.wikipedia.org');
      expect(uri.queryParameters['generator'], 'geosearch');
      expect(uri.queryParameters['ggscoord'], '31.2001|29.9187');
      expect(uri.queryParameters['ggsradius'], '10000');
      expect(uri.queryParameters['prop'], contains('pageimages'));
    });

    test('a body that is not JSON is a failure, not an empty list', () async {
      final WikipediaPlacesService service = WikipediaPlacesService(
        client: MockClient((_) async => http.Response('<html>oops</html>', 200)),
      );

      await expectLater(
        service.fetchPlaces(),
        throwsA(isA<WikipediaPlacesException>()),
      );
    });
  });

  group('Nominatim search', () {
    test('a result becomes a Place with a category from its type', () {
      final NominatimPlacesService service = NominatimPlacesService(
        client: MockClient((_) async => http.Response(_nominatimJson, 200)),
      );

      final List<Place> places = service.parseResponse(_nominatimJson);

      expect(places.length, 2);
      expect(places.first.name, 'Citadel of Qaitbay');
      expect(places.first.source, PlaceSource.nominatim);
      expect(places.first.category, PlaceCategory.attraction);
      expect(places[1].category, PlaceCategory.restaurant);
    });

    test('the request is limited to the Alexandria box and to Egypt', () {
      final NominatimPlacesService service = NominatimPlacesService(
        client: MockClient((_) async => http.Response(_nominatimJson, 200)),
      );

      final Uri uri = service.buildUri('Qaitbay Citadel');
      expect(uri.host, 'nominatim.openstreetmap.org');
      expect(uri.queryParameters['q'], 'Qaitbay Citadel');
      expect(uri.queryParameters['bounded'], '1');
      expect(uri.queryParameters['viewbox'], '29.85,31.3,30.05,31.15');
      expect(uri.queryParameters['countrycodes'], 'eg');
    });

    test('an empty search never reaches the network', () async {
      int calls = 0;
      final NominatimPlacesService service = NominatimPlacesService(
        client: MockClient((_) async {
          calls++;
          return http.Response(_nominatimJson, 200);
        }),
      );

      expect(await service.search('   '), isEmpty);
      expect(calls, 0);
    });
  });
}
