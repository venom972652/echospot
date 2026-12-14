import 'dart:math';

import 'package:echospot/models/place.dart';
import 'package:echospot/providers/auth_provider.dart';
import 'package:echospot/providers/discover_provider.dart';
import 'package:echospot/providers/favorites_provider.dart';
import 'package:echospot/providers/navigation_provider.dart';
import 'package:echospot/providers/story_provider.dart';
import 'package:echospot/screens/create_echo_screen.dart';
import 'package:echospot/screens/discover_screen.dart';
import 'package:echospot/screens/profile_screen.dart';
import 'package:echospot/services/auth_repository.dart';
import 'package:echospot/services/favorites_repository.dart';
import 'package:echospot/services/image_storage.dart';
import 'package:echospot/services/overpass_service.dart';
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

Widget _wrap(Widget child, {http.Client? client}) {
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
}
