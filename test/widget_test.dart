import 'dart:math';

import 'package:echospot/models/place.dart';
import 'package:echospot/providers/auth_provider.dart';
import 'package:echospot/providers/discover_provider.dart';
import 'package:echospot/providers/favorites_provider.dart';
import 'package:echospot/providers/navigation_provider.dart';
import 'package:echospot/providers/notification_provider.dart';
import 'package:echospot/providers/place_photo_provider.dart';
import 'package:echospot/providers/place_search_provider.dart';
import 'package:echospot/providers/story_provider.dart';
import 'package:echospot/screens/create_echo_screen.dart';
import 'package:echospot/models/app_user.dart';
import 'package:echospot/models/story.dart';
import 'package:echospot/widgets/story_card.dart';
import 'package:echospot/screens/discover_screen.dart';
import 'package:echospot/screens/place_details_screen.dart';
import 'package:echospot/screens/profile_screen.dart';
import 'package:echospot/services/auth_repository.dart';
import 'package:echospot/services/favorites_repository.dart';
import 'package:echospot/services/image_storage.dart';
import 'package:echospot/services/notification_service.dart';
import 'package:echospot/services/place_photo_service.dart';
import 'package:echospot/services/nominatim_places_service.dart';
import 'package:echospot/services/overpass_service.dart';
import 'package:echospot/services/places_service.dart';
import 'package:echospot/services/wikipedia_places_service.dart';
import 'package:echospot/services/user_repository.dart';
import 'package:echospot/services/story_repository.dart';
import 'package:echospot/utils/app_theme.dart';
import 'package:echospot/widgets/mystery_spot_dialog.dart';
import 'package:echospot/widgets/place_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

const String _placesJson = '''
{
  "elements": [
    {
      "type": "node",
      "id": 1,
      "lat": 31.2139,
      "lon": 29.8853,
      "tags": {"name": "Qaitbay Citadel", "historic": "castle"}
    },
    {
      "type": "way",
      "id": 2,
      "center": {"lat": 31.2880, "lon": 30.0160},
      "tags": {"name": "Montazah Park", "leisure": "park"}
    }
  ]
}
''';

/// The same two places, as Wikipedia GeoSearch returns them: the main feed
/// now, so the tests need a Wikipedia answer as well as an Overpass one.
const String _wikipediaJson = '''
{"query":{"pages":{
 "101":{"pageid":101,"title":"Qaitbay Citadel",
  "coordinates":[{"lat":31.2139,"lon":29.8853}],
  "thumbnail":{"source":"https://upload.wikimedia.org/qaitbay.jpg"},
  "extract":"The Citadel of Qaitbay is a 15th-century defensive fortress in Alexandria."},
 "102":{"pageid":102,"title":"Montazah Park",
  "coordinates":[{"lat":31.288,"lon":30.016}],
  "extract":"Montazah Park is a large public park on the east side of Alexandria."}
}}}
''';

http.Client _okClient() {
  return MockClient((http.Request request) async {
    final String body = request.url.host.contains('wikipedia')
        ? _wikipediaJson
        : _placesJson;
    return http.Response(
      body,
      200,
      headers: <String, String>{'content-type': 'application/json'},
    );
  });
}

http.Client _failingClient() {
  return MockClient((http.Request request) async {
    return http.Response('server busy', 502);
  });
}

/// One client stands in for all three sources: it answers with Overpass JSON,
/// which the Wikipedia reader treats as "no pages" and the Overpass reader
/// reads as places.
PlacesService _placesService(http.Client client) {
  return PlacesService(
    wikipedia: WikipediaPlacesService(client: client),
    nominatim: NominatimPlacesService(client: client),
    overpass: OverpassService(
      client: client,
      retryDelays: const <Duration>[Duration.zero, Duration.zero],
    ),
  );
}

Widget _wrap(
  Widget child, {
  http.Client? client,
  NotificationService? notifications,
  UserRepository? users,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<NavigationProvider>(
        create: (BuildContext context) => NavigationProvider(),
      ),
      ChangeNotifierProvider<AuthProvider>(
        create: (BuildContext context) =>
            AuthProvider(repository: InMemoryAuthRepository()),
      ),
      ChangeNotifierProvider<DiscoverProvider>(
        create: (BuildContext context) =>
            DiscoverProvider(service: _placesService(client ?? _okClient())),
      ),
      ChangeNotifierProvider<StoryProvider>(
        create: (BuildContext context) => StoryProvider(
          repository: InMemoryStoryRepository(),
          imageStorage: InMemoryImageStorage(),
        ),
      ),
      ChangeNotifierProvider<FavoritesProvider>(
        create: (BuildContext context) =>
            FavoritesProvider(repository: InMemoryFavoritesRepository()),
      ),
      ChangeNotifierProvider<PlaceSearchProvider>(
        create: (BuildContext context) =>
            PlaceSearchProvider(service: _placesService(client ?? _okClient())),
      ),
      ChangeNotifierProvider<PlacePhotoProvider>(
        create: (BuildContext context) => PlacePhotoProvider(
          service: InMemoryPlacePhotoService(),
        ),
      ),
      ChangeNotifierProvider<NotificationProvider>(
        create: (BuildContext context) => NotificationProvider(
          service:
              notifications ??
              InMemoryNotificationService(token: 'test-device-token'),
          users: users ?? InMemoryUserRepository(),
        ),
      ),
    ],
    child: MaterialApp(theme: AppTheme.dark, home: child),
  );
}

/// Gives the test a tall surface so long pages are built without scrolling.
void _useTallSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1200, 3000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// Lets the fake HTTP answer arrive without waiting for the skeleton
/// animation to finish (which never happens).
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 100));
}


/// Runs a screen at an exact logical size and returns whatever the framework
/// reported. A RenderFlex overflow shows up here as a non-null exception, which
/// is exactly the failure this test is meant to catch.
Future<Object?> _pumpAtSize(
  WidgetTester tester,
  Widget screen,
  Size size,
) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(_wrap(screen));
  await _settle(tester);
  return tester.takeException();
}

void _responsiveTests() {
  testWidgets('Discover lays out at 320 dp wide with no overflow', (
    WidgetTester tester,
  ) async {
    final Object? error = await _pumpAtSize(
      tester,
      const DiscoverScreen(),
      const Size(320, 640),
    );

    expect(error, isNull);
    expect(find.text('Qaitbay Citadel'), findsOneWidget);
  });

  testWidgets('Discover shows two columns on a wide screen', (
    WidgetTester tester,
  ) async {
    final Object? error = await _pumpAtSize(
      tester,
      const DiscoverScreen(),
      const Size(1000, 900),
    );

    expect(error, isNull);
    final GridView grid = tester.widget<GridView>(find.byType(GridView));
    final SliverGridDelegateWithMaxCrossAxisExtent delegate =
        grid.gridDelegate as SliverGridDelegateWithMaxCrossAxisExtent;
    expect(delegate.maxCrossAxisExtent, 480);
    // 1000 dp of usable width is more than two tiles of 480, so the grid has
    // to place at least two of them side by side.
    final Size cardSize = tester.getSize(find.byType(PlaceCard).first);
    expect(cardSize.width, lessThan(500));
  });

  testWidgets('Place Details lays out at 320 dp with a very long name', (
    WidgetTester tester,
  ) async {
    const Place place = Place(
      id: 'node-long',
      name: 'Alexandria National Museum of the Graeco-Roman Antiquities and '
          'the Underwater Discoveries of the Eastern Harbour',
      category: PlaceCategory.attraction,
      latitude: 31.1993,
      longitude: 29.9069,
      source: PlaceSource.wikipedia,
      summary: 'A very long description that has to wrap instead of pushing '
          'the card wider than the screen it is drawn on, which is the whole '
          'point of this test.',
      articleTitle: 'Alexandria National Museum',
    );

    final Object? error = await _pumpAtSize(
      tester,
      const PlaceDetailsScreen(place: place),
      const Size(320, 640),
    );

    expect(error, isNull);
  });

  testWidgets('Discover survives large system text at 320 dp', (
    WidgetTester tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final Object? error = await _pumpAtSize(
      tester,
      const DiscoverScreen(),
      const Size(320, 640),
    );

    expect(error, isNull);
  });

  testWidgets('Profile lays out at 320 dp wide with no overflow', (
    WidgetTester tester,
  ) async {
    final Object? error = await _pumpAtSize(
      tester,
      const ProfileScreen(),
      const Size(320, 640),
    );

    expect(error, isNull);
  });

  testWidgets('Create an Echo lays out at 320 dp wide with no overflow', (
    WidgetTester tester,
  ) async {
    final Object? error = await _pumpAtSize(
      tester,
      const CreateEchoScreen(),
      const Size(320, 640),
    );

    expect(error, isNull);
  });
}

void main() {
  testWidgets('Discover shows real places from the service', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_wrap(const DiscoverScreen()));
    await _settle(tester);

    expect(find.text('Qaitbay Citadel'), findsOneWidget);
    expect(find.text('Montazah Park'), findsOneWidget);
  });

  testWidgets('Discover shows an error state with Retry when it fails', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _wrap(const DiscoverScreen(), client: _failingClient()),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(seconds: 4));

    expect(find.text('Could not load places'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('Discover filters by category', (WidgetTester tester) async {
    await tester.pumpWidget(_wrap(const DiscoverScreen()));
    await _settle(tester);

    await tester.tap(find.text('Parks'));
    await _settle(tester);

    expect(find.text('Montazah Park'), findsOneWidget);
  });

  testWidgets('Mystery Spot reveals one place after the suspense', (
    WidgetTester tester,
  ) async {
    const List<Place> places = <Place>[
      Place(
        id: 'node-1',
        name: 'Qaitbay Citadel',
        category: PlaceCategory.historic,
        latitude: 31.2139,
        longitude: 29.8853,
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: MysterySpotDialog(places: places, random: Random(7)),
        ),
      ),
    );

    expect(find.text('Listening to the city...'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 2400));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Your mystery spot'), findsOneWidget);
    expect(find.text('Qaitbay Citadel'), findsOneWidget);
    expect(find.text('Open details'), findsOneWidget);
  });

  testWidgets('Create an Echo validates the required fields', (
    WidgetTester tester,
  ) async {
    _useTallSurface(tester);
    await tester.pumpWidget(_wrap(const CreateEchoScreen()));

    await tester.tap(find.text('Publish Echo'));
    await tester.pump();

    expect(find.text('Give your story a title.'), findsOneWidget);
    expect(find.text('Write a few words about the place.'), findsOneWidget);
  });

  testWidgets('Profile shows the signed in user and empty sections', (
    WidgetTester tester,
  ) async {
    _useTallSurface(tester);
    await tester.pumpWidget(_wrap(const ProfileScreen()));
    await _settle(tester);

    expect(find.text('Omar'), findsOneWidget);
    expect(find.text('omar@echospot.app'), findsOneWidget);
    expect(find.text('No stories yet'), findsOneWidget);
    expect(find.text('Nothing saved yet'), findsOneWidget);
  });

  testWidgets('a published story appears on the place through the stream', (
    WidgetTester tester,
  ) async {
    _useTallSurface(tester);
    const Place place = Place(
      id: 'node-1',
      name: 'Qaitbay Citadel',
      category: PlaceCategory.historic,
      latitude: 31.2139,
      longitude: 29.8853,
    );

    await tester.pumpWidget(_wrap(const PlaceDetailsScreen(place: place)));
    await _settle(tester);

    expect(find.text('No stories here yet'), findsOneWidget);

    final BuildContext context = tester.element(
      find.byType(PlaceDetailsScreen),
    );
    await context.read<StoryProvider>().publish(
      user: const AppUser(
        uid: 'demo-user',
        email: 'omar@echospot.app',
        username: 'Omar',
      ),
      place: place,
      title: 'The night the lighthouse went dark',
      description: 'I walked there at midnight and the gate was open.',
    );
    await _settle(tester);

    expect(find.text('The night the lighthouse went dark'), findsOneWidget);
    expect(find.text('No stories here yet'), findsNothing);
  });

  testWidgets('a saved place appears in the profile through the stream', (
    WidgetTester tester,
  ) async {
    _useTallSurface(tester);
    await tester.pumpWidget(_wrap(const ProfileScreen()));
    await _settle(tester);

    expect(find.text('Nothing saved yet'), findsOneWidget);

    final BuildContext context = tester.element(find.byType(ProfileScreen));
    await context.read<FavoritesProvider>().toggle(
      userId: 'demo-user',
      place: const Place(
        id: 'node-2',
        name: 'Montazah Park',
        category: PlaceCategory.park,
        latitude: 31.2880,
        longitude: 30.0160,
      ),
    );
    await _settle(tester);

    expect(find.text('Montazah Park'), findsOneWidget);
    expect(find.text('Nothing saved yet'), findsNothing);
  });

  testWidgets('a story with an embedded image renders it', (
    WidgetTester tester,
  ) async {
    // A 1x1 transparent PNG, small enough to sit in the test file.
    const String tinyPng =
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQ'
        'DwAEhQGAhKmMIQAAAABJRU5ErkJggg==';

    final Story story = Story(
      storyId: 'story-1',
      userId: 'demo-user',
      username: 'Omar',
      placeId: 'node-1',
      placeName: 'Qaitbay Citadel',
      title: 'The night the lighthouse went dark',
      description: 'I walked there at midnight and the gate was open.',
      imageData: 'data:image/png;base64,$tinyPng',
      createdAt: DateTime.now(),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(body: StoryCard(story: story)),
      ),
    );
    await tester.pump();

    final Image image = tester.widget<Image>(find.byType(Image));
    expect(image.image, isA<MemoryImage>());
    expect((image.image as MemoryImage).bytes.isNotEmpty, isTrue);
    expect(find.text('The night the lighthouse went dark'), findsOneWidget);
  });

  testWidgets('turning notifications on saves the device token', (
    WidgetTester tester,
  ) async {
    _useTallSurface(tester);
    final InMemoryUserRepository users = InMemoryUserRepository();

    await tester.pumpWidget(
      _wrap(
        const ProfileScreen(),
        users: users,
        notifications: InMemoryNotificationService(
          token: 'test-device-token',
        ),
      ),
    );
    await _settle(tester);

    // Signing in registers the device, so the token is already on the user
    // document and the switch reads as on.
    expect(users.tokens['demo-user'], 'test-device-token');
    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);

    // Turning it off removes the token again.
    await tester.tap(find.byType(Switch));
    await _settle(tester);
    expect(users.tokens['demo-user'], isNull);
    final SelectableText tokenField = tester.widget<SelectableText>(
      find.byType(SelectableText),
    );
    expect(tokenField.data, 'test-device-token');
  });

  testWidgets('a card shows its Wikipedia photo, and a tile when there is none', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_wrap(const DiscoverScreen()));
    await _settle(tester);

    // Qaitbay Citadel arrives from Wikipedia with a thumbnail; Montazah Park
    // arrives without one, so it keeps the coloured tile and its category icon.
    expect(find.byType(Image), findsOneWidget);
    expect(find.byIcon(Icons.park_outlined), findsOneWidget);
  });

  testWidgets('Create an Echo can pick a place from inside the flow', (
    WidgetTester tester,
  ) async {
    _useTallSurface(tester);
    await tester.pumpWidget(_wrap(const CreateEchoScreen()));
    await _settle(tester);

    expect(find.text('Choose a place'), findsOneWidget);

    await tester.tap(find.text('Choose a place'));
    await _settle(tester);
    await _settle(tester);

    // The picker searched Overpass itself and shows the mocked places.
    expect(find.text('Qaitbay Citadel'), findsOneWidget);

    await tester.tap(find.text('Qaitbay Citadel'));
    // The sheet animates away before the form shows the chosen place.
    await tester.pumpAndSettle();

    // The chosen place is now the one the story will be attached to.
    expect(find.text('Qaitbay Citadel'), findsOneWidget);
    expect(find.text('Choose a place'), findsNothing);
  });

  group('Responsiveness', _responsiveTests);
}
