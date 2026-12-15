# EchoSpot

**Discover the stories behind places.**

EchoSpot is a Flutter and Firebase app for discovering real places around
Alexandria and reading, or writing, the community stories attached to them.

ANU Mobile Programming, Team 20.
Members: Elsayed Mohamed Elsayed 2405121, Omar Atef Mahmoud 2305099,
Mohamed Ibrahim Mohamed 2405095, Ahmed Mohamed Ahmed Refaey 2305125.

---

## What works today

- **Authentication** with Firebase Authentication: create an account with a
  name, email and password, sign in, sign out, and a gate that restores the
  saved session when the app opens. Wrong password, unknown account, weak
  password and duplicate email each get their own message.
- **Registration writes a profile document** to the `users` collection
  (`uid`, `name`, `email`, `createdAt`).
- **Discover** loads real places from **three sources in a fixed order**, so the
  screen fills even when one of them is down:
  1. **Wikipedia GeoSearch** (MediaWiki API) is the main feed. One keyless
     request returns the notable places within 10 km of central Alexandria,
     each with its coordinates, a short extract and a real photo, nearest
     first. This is the source that fills the list.
  2. **Nominatim** (OpenStreetMap search) answers the search box, because
     Wikipedia lists what is nearby rather than finding a place by name. The
     search is limited to the same Alexandria box and to Egypt.
  3. **Overpass mirrors** (`overpass.kumi.systems`, then
     `overpass.private.coffee`, then `overpass-api.de`) are tried last for the
     richer OpenStreetMap tags. Each mirror gets one short attempt; a 429, any
     5xx, a body that is not JSON, or a timeout moves straight to the next one.
     `overpass-api.de` is deliberately last: it answered 502 on every probe
     while this build was made.
  Category chips (historical, parks, food and drink, attractions), a search box,
  loading skeletons, an empty state, an error state with a Retry button, pull to
  refresh, and an in-memory cache that shows the last successful result when
  the network fails. The footer says which source answered.
- **Responsive list.** The results are a grid that decides its own column count
  (`maxCrossAxisExtent: 480`): one column on a phone, two or more on a tablet or
  in landscape, with wider page padding above 900 dp. The tile height follows the
  system text scale (`96 + 40 * textScale`), so large accessibility text does not
  overflow a card, and every long text has a line limit and an ellipsis or wraps
  inside an `Expanded`.
- **Place photos.** Every place gets a free photo from Wikipedia: the app
  searches the article for the place name plus the city, takes its thumbnail,
  caches it in memory and credits the article under the photo. When there is no
  match, or no network, the card falls back to a category-coloured placeholder
  instead of an empty box.
- **Place details** show the name, category, coordinates, the official
  OpenStreetMap information and the community stories for that place, plus a
  heart that saves the place to the user's favourites.
- **Live data.** The stories of a place and the user's own stories and
  favourites are Firestore snapshot streams, so a story written on one phone
  appears on another one without a refresh.
- **Loading, empty and error states on every data screen**, each error with its
  own Retry action (Discover, Place Details, My Profile).
- **OpenStreetMap attribution** is shown on Discover, where the places come
  from, and on the details screen next to the official information.
- **Create an Echo**: a real form with its own place picker (search the same
  Overpass data without leaving the form), a gallery image picker
  (`image_picker`), title and description validation, compression progress and
  success or failure messages. The photo is resized and compressed on the
  phone, then saved inside the story document, and the story goes to the
  `stories` collection.
- **Push notifications** with Firebase Cloud Messaging: after sign-in the app
  asks for permission (Android 13+ shows the system prompt), gets the device
  token, saves it on the user document as `fcmToken` and refreshes it when
  Firebase replaces it. A message that arrives while the app is open is shown
  as an in-app banner; in the background and when closed, Android shows it in
  the tray. The Profile screen has a small switch for this and shows the token
  so it can be copied into the Firebase console for a test.
- **My Profile** shows the signed in user, the number of stories and
  favourites, the stories they wrote, their saved places and a logout button.
- **Mystery Spot**: a button on Discover that plays a short suspense animation
  and then reveals one random place from the current list, with a way into its
  details.

## What is not implemented yet

- **Security rules are written but not deployed.** `firestore.rules` and
  `storage.rules` are in the repository; they must be published in the Firebase
  console (or with the Firebase CLI) before the app is used by anyone else.
- **Live Firebase calls have not been exercised from a running app.** The code
  is wired and compiles, but signing up, writing a story and uploading an image
  have to be tried on a device or emulator.
- **The app has not been run on a physical device or emulator in this
  environment.** Verification was static analysis, widget tests and an Android
  build; nobody has watched the screens on a phone yet.
- **No iOS or web configuration.** Only the Android app is set up
  (`android/app/google-services.json`).
- **Firebase Storage is not used by this build.** Storage is a paid feature and
  needs the Blaze plan, so photos are compressed on the device and embedded in
  the story document instead. The Storage implementation is still in the
  repository behind a one-line switch (see below).
- **No map view, no push notifications, no password reset screen.** The place
  list is text only.

## Tech stack

| Layer | Choice |
|---|---|
| UI | Flutter 3.50.3 / Dart 3.14.3, Material 3 (`package:material_ui`) |
| State | Provider (`ChangeNotifier`) |
| Auth | Firebase Authentication (email and password) |
| Database | Cloud Firestore (`users`, `stories`, `favorites`) |
| Photos | compressed on the device (`image` package), stored in the story document as base64. Firebase Storage is implemented but needs the Blaze plan |
| Notifications | Firebase Cloud Messaging (`firebase_messaging`), token saved on the user document, in-app banner in the foreground |
| Place photos | Wikipedia / Wikimedia REST API over `http`, keyless, cached in memory, with a coloured placeholder fallback |
| Places | Wikipedia GeoSearch (main feed), Nominatim (name search), Overpass mirrors (OpenStreetMap tags), all over `http` and all keyless |
| Images | `image_picker` |

Colours: navy `#0B132B` background, charcoal `#1B2029` cards and bottom bar,
warm amber `#FFB454` accent, 20 px rounded cards.

## How to run it

```bash
flutter --version          # 3.50.3 or newer (Material widgets live in material_ui)
flutter pub get
flutter analyze            # must print "No issues found!"
flutter test               # widget tests
flutter run                # with a phone or emulator attached
flutter build apk --release
```

The release APK lands in `build/app/outputs/flutter-apk/app-release.apk`.

Android toolchain used to build it: JDK 17 (Temurin 17.0.21.1), Android SDK
platform 36 with build-tools 36.0.0, Gradle 9.5.0, Android Gradle Plugin 9.3.1.

## Firebase configuration

The project is already pointed at the Firebase project **echo-spot-f9518**
(project number 389270770791, storage bucket
`echo-spot-f9518.firebasestorage.app`).

1. In the Firebase console, add an Android app with package name
   `com.omar.echospot` and download `google-services.json`.
2. Put it at `android/app/google-services.json` (it is already there for this
   project).
3. Enable **Authentication -> Email/Password** and create **Firestore
   Database**. Storage is optional and needs the paid Blaze plan; this build
   does not need it.
4. Publish **`firestore.rules`** in the console under Firestore Database >
   Rules. `storage.rules` is only needed if you move to the Blaze plan and
   switch Storage back on; it expects images at `stories/{uid}/{storyId}.jpg`,
   which is the path that implementation uploads to.
5. `flutter run`.

The Gradle side is already set up: `com.google.gms.google-services` version
4.4.4 is applied in `android/app/build.gradle.kts` and declared in
`android/settings.gradle.kts`.

## Credits the app shows

- Places: Wikipedia articles near Alexandria (CC BY-SA) when the GeoSearch feed
  answers, and OpenStreetMap contributors through Nominatim or the Overpass
  mirrors when they answer. The line under the Discover list changes to match
  the source that actually answered, and the details screen credits the
  article or the OpenStreetMap tags it used.
- Photos: Wikipedia, with the article title under each place photo.

## Sending a test notification

1. Open the app and sign in. Profile > Notifications shows the device token
   (copy it with the button next to it). The token is the value that identifies
   this installation; it is saved on the user document as `fcmToken`.
2. In the Firebase console: **Messaging > Create campaign > Notifications >
   Send test message**, paste the token and send.
3. With the app in the foreground a banner appears at the bottom of the screen.
   With the app in the background or closed, the message arrives in the Android
   notification tray.

What is **not** implemented: there is no server or Cloud Function that sends
notifications on its own. Nothing sends a message automatically when a story is
published. The console test message is the demonstration path, and a server-side
sender would be the next step (a Cloud Function on the Blaze plan, or any
backend that posts to the FCM HTTP v1 API with the token stored on the user
document).

## Switching photo storage to Firebase Storage later

Photos are compressed on the device and stored in the story document, which
works on the free Spark plan. To use Firebase Storage instead (Blaze plan
required):

1. Upgrade the Firebase project to Blaze and enable Storage.
2. Publish `storage.rules`.
3. In `lib/main.dart`, set `const bool useFirebaseStorage = true;`.

Nothing else changes: both implementations sit behind the same `ImageStorage`
interface, and the story model and the story card already read a download URL
when one is present.

## Folder structure

```
lib/
  main.dart              app start: Firebase init, providers
  app.dart               MaterialApp and theme
  models/                place.dart, story.dart, app_user.dart
  services/              places (source order), Wikipedia GeoSearch, Nominatim,
                         Overpass, auth, stories, favourites, image storage
                         (each with an in-memory and a Firebase implementation)
  providers/             auth, discover, story, favourites, navigation
  screens/               auth_gate, splash, auth, main_shell, discover,
                         place_details, create_echo, profile
  widgets/               place card, category chips, search field, skeletons,
                         state views, inline error, story card,
                         mystery spot dialog
  utils/                 colours, theme, category icons, date formatting
firestore.rules          Firestore security rules
storage.rules            Storage security rules
test/                    places_service_test, overpass_service_test,
                         place_photo_service_test, image_storage_test and
                         widget_test: 47 tests in total, six of them at a
                         fixed screen size to catch overflow
```

## What is stubbed, plainly

- Nothing in the UI is fake: every screen reads and writes through a real
  service.
- The only stand-ins are the **in-memory implementations** of the repository
  interfaces (`InMemoryAuthRepository`, `InMemoryStoryRepository`,
  `InMemoryFavoritesRepository`, `InMemoryImageStorage`). They exist so the
  screens can be tested without a network, and they are what the tests use.
  The app itself uses the Firebase versions.
- The security rules are **written but not deployed**: publishing them in the
  Firebase console is the one setup step that has to be done by hand.
