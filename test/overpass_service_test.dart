import 'package:echospot/models/place.dart';
import 'package:echospot/services/overpass_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const String _answer = '''
{"elements":[{"type":"node","id":1,"lat":31.2,"lon":29.9,
"tags":{"name":"Qaitbay Citadel","historic":"castle"}}]}
''';

OverpassService _service(http.Client client) {
  return OverpassService(
    client: client,
    // No real waiting inside tests.
    retryDelays: const <Duration>[Duration.zero, Duration.zero],
  );
}

void main() {
  test('the All query is four clauses in a small box with a hard cap', () {
    final OverpassService service = _service(MockClient((_) async {
      return http.Response(_answer, 200);
    }));

    final String query = service.buildQuery(null);

    expect('nwr'.allMatches(query).length, 4);
    expect(query, contains('(31.15,29.85,31.3,30.05)'));
    expect(query, contains('out center 40;'));
    expect(query, isNot(contains('31.05')));
  });

  test('a single category query is two clauses at most', () {
    final OverpassService service = _service(MockClient((_) async {
      return http.Response(_answer, 200);
    }));

    expect('nwr'.allMatches(service.buildQuery(PlaceCategory.historic)).length, 1);
    expect('nwr'.allMatches(service.buildQuery(PlaceCategory.park)).length, 2);
    expect('nwr'.allMatches(service.buildQuery(PlaceCategory.restaurant)).length, 2);
    expect('nwr'.allMatches(service.buildQuery(PlaceCategory.attraction)).length, 2);
  });

  test('a 502 from the first mirror moves on to the next mirror', () async {
    int calls = 0;
    final OverpassService service = _service(
      MockClient((http.Request request) async {
        calls++;
        if (calls == 1) {
          return http.Response('server at capacity', 502);
        }
        return http.Response(_answer, 200);
      }),
    );

    final List<Place> places = await service.fetchPlaces();

    expect(calls, 2);
    expect(places.single.name, 'Qaitbay Citadel');
  });

  test('the mirrors are tried in order and overpass-api.de is last', () async {
    final List<String> hosts = <String>[];
    final OverpassService service = _service(
      MockClient((http.Request request) async {
        hosts.add(request.url.host);
        return http.Response('502 Gateway Timeout', 502);
      }),
    );

    await expectLater(service.fetchPlaces(), throwsA(isA<OverpassException>()));

    expect(hosts, <String>[
      'overpass.kumi.systems',
      'overpass.private.coffee',
      'overpass-api.de',
    ]);
  });

  test('a 429 ends as a busy-server message, not a network message', () async {
    final OverpassService service = _service(
      MockClient((http.Request request) async {
        return http.Response('slow down', 429);
      }),
    );

    await expectLater(
      service.fetchPlaces(),
      throwsA(
        isA<OverpassException>()
            .having((OverpassException e) => e.isBusy, 'isBusy', isTrue)
            .having(
              (OverpassException e) => e.message,
              'message',
              contains('busy'),
            ),
      ),
    );
  });

  test('a 200 that is not JSON is treated as a failure', () async {
    final OverpassService service = _service(
      MockClient((http.Request request) async {
        return http.Response('<html>OSM3S Response error</html>', 200);
      }),
    );

    await expectLater(
      service.fetchPlaces(),
      throwsA(isA<OverpassException>()),
    );
  });

  test('no connection is reported as no connection', () async {
    final OverpassService service = _service(
      MockClient((http.Request request) async {
        throw http.ClientException('offline');
      }),
    );

    await expectLater(
      service.fetchPlaces(),
      throwsA(
        isA<OverpassException>()
            .having((OverpassException e) => e.isBusy, 'isBusy', isFalse)
            .having(
              (OverpassException e) => e.message,
              'message',
              contains('internet'),
            ),
      ),
    );
  });
}
