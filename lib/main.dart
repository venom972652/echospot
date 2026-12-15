import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'providers/auth_provider.dart';
import 'providers/discover_provider.dart';
import 'providers/favorites_provider.dart';
import 'providers/navigation_provider.dart';
import 'providers/notification_provider.dart';
import 'providers/place_photo_provider.dart';
import 'providers/place_search_provider.dart';
import 'providers/story_provider.dart';
import 'services/compressed_image_storage.dart';
import 'services/firebase_favorites_repository.dart';
import 'services/firebase_image_storage.dart';
import 'services/firebase_story_repository.dart';

/// Where story photos are stored.
///
/// `false`: the photo is compressed on the device and saved inside the story
/// document. This works on the free Spark plan and is what the app ships with.
/// `true`: the photo goes to Firebase Storage, which NEEDS THE BLAZE PLAN.
/// Flipping this one value is the whole change.
const bool useFirebaseStorage = false;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Reads android/app/google-services.json at build time and starts Firebase.
  await Firebase.initializeApp();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<NavigationProvider>(
          create: (BuildContext context) => NavigationProvider(),
        ),
        ChangeNotifierProvider<AuthProvider>(
          create: (BuildContext context) => AuthProvider(),
        ),
        ChangeNotifierProvider<DiscoverProvider>(
          create: (BuildContext context) => DiscoverProvider(),
        ),
        ChangeNotifierProvider<StoryProvider>(
          create: (BuildContext context) => StoryProvider(
            repository: FirestoreStoryRepository(),
            imageStorage: useFirebaseStorage
                ? FirebaseImageStorage()
                : const CompressedImageStorage(),
          ),
        ),
        ChangeNotifierProvider<PlaceSearchProvider>(
          create: (BuildContext context) => PlaceSearchProvider(),
        ),
        ChangeNotifierProvider<PlacePhotoProvider>(
          create: (BuildContext context) => PlacePhotoProvider(),
        ),
        ChangeNotifierProvider<NotificationProvider>(
          create: (BuildContext context) => NotificationProvider(),
        ),
        ChangeNotifierProvider<FavoritesProvider>(
          create: (BuildContext context) => FavoritesProvider(
            repository: FirestoreFavoritesRepository(),
          ),
        ),
      ],
      child: const EchoSpotApp(),
    ),
  );
}
