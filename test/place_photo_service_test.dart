import 'package:echospot/models/place.dart';
import 'package:echospot/models/place_photo.dart';
import 'package:echospot/services/place_photo_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const Place _place = Place(
  id: 'node-1',
  name: 'Qaitbay Citadel',
  category: PlaceCategory.historic,
  latitude: 31.2139,
  longitude: 29.8853,
);

const String _answerWithPhoto = '''
{
  "batchcomplete": true,
  "query": {
    "pages": {
      "12345": {
        "pageid": 12345,
        "ns": 0,
        "title": "Qaitbay Citadel",
        "index": 1,
        "thumbnail": {
          "source": "https://upload.wikimedia.org/qaitbay.jpg",
          "width": 480,
          "height": 320
        },
        "pageimage": "Qaitbay_Citadel.jpg"
      }
    }
  }
}
''';

const String _answerWithoutPhoto = '''
{
  "batchcomplete": true,
  "query": {
    "pages": {
      "999": {
        "pageid": 999,
        "ns": 0,
        "title": "Some Street",
        "index": 1
      }
    }
  }
}
''';

void main() {
  test('a Wikipedia answer with a thumbnail becomes a photo with credit', () {
    final PlacePhoto? photo = WikipediaPlacePhotoService.parseResponse(
      _answerWithPhoto,
    );

    expect(photo, isNotNull);
    expect(photo!.url, 'https://upload.wikimedia.org/qaitbay.jpg');
    expect(photo.articleTitle, 'Qaitbay Citadel');
    expect(photo.attribution, contains('Wikipedia'));
  });

  test('an answer without a thumbnail gives no photo', () {
    expect(WikipediaPlacePhotoService.parseResponse(_answerWithoutPhoto), isNull);
    expect(WikipediaPlacePhotoService.parseResponse('not json'), isNull);
    expect(WikipediaPlacePhotoService.parseResponse('{"query":{}}'), isNull);
  });

  test('the lookup asks Wikipedia for the place and caches the answer', () async {
    int requests = 0;
    final http.Client client = MockClient((http.Request request) async {
      requests++;
      expect(request.url.host, 'en.wikipedia.org');
      expect(request.url.queryParameters['gsrsearch'], contains('Qaitbay'));
      return http.Response(
        _answerWithPhoto,
        200,
        headers: <String, String>{'content-type': 'application/json'},
      );
    });

    final WikipediaPlacePhotoService service = WikipediaPlacePhotoService(
      client: client,
    );

    final PlacePhoto? first = await service.photoFor(_place);
    final PlacePhoto? second = await service.photoFor(_place);

    expect(first?.url, 'https://upload.wikimedia.org/qaitbay.jpg');
    expect(second?.url, first?.url);
    expect(requests, 1);
  });

  test('a network failure is silent and gives no photo', () async {
    final http.Client client = MockClient((http.Request request) async {
      throw http.ClientException('offline');
    });

    final WikipediaPlacePhotoService service = WikipediaPlacePhotoService(
      client: client,
    );

    expect(await service.photoFor(_place), isNull);
  });
}
