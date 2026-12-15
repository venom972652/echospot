import 'dart:math';

import 'package:echospot/models/place.dart';
import 'package:echospot/providers/auth_provider.dart';
import 'package:echospot/providers/discover_provider.dart';
import 'package:echospot/providers/favorites_provider.dart';
import 'package:echospot/providers/navigation_provider.dart';
import 'package:echospot/providers/notification_provider.dart';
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
import 'package:echospot/services/overpass_service.dart';
import 'package:echospot/services/user_repository.dart';
import 'package:echospot/services/story_repository.dart';
import 'package:echospot/utils/app_theme.dart';
import 'package:echospot/widgets/mystery_spot_dialog.dart';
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

http.Client _okClient() {
  return MockClient((http.Request request) async {
    return http.Response(
      _placesJson,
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
        create: (BuildContext context) => DiscoverProvider(
          service: OverpassService(client: client ?? _okClient()),
        ),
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
}
