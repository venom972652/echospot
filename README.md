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
- **Discover** loads real places from the Overpass API (OpenStreetMap) inside
  an Alexandria bounding box, with category chips (historical, parks, food and
  drink, attractions), a search box, loading skeletons, an empty state, an
  error state with a Retry button, pull to refresh, and an in-memory cache that
  shows the last successful result when the network fails.
- **Place details** show the name, category, coordinates, the official
  OpenStreetMap information and the community stories for that place, plus a
  heart that saves the place to the user's favourites.
- **Create an Echo**: a real form with a place picker, a gallery image picker
  (`image_picker`), title and description validation, upload progress and
  success or failure messages. The image goes to Firebase Storage and the story
  to the `stories` collection.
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
- **No map view, no push notifications, no password reset screen.** The place
  list is text only.
- **Stories and favourites load with one-off queries, not live streams.**
  Firestore streams are the next step if real-time updates are wanted.

## Tech stack

| Layer | Choice |
|---|---|
| UI | Flutter 3.50.3 / Dart 3.14.3, Material 3 (`package:material_ui`) |
| State | Provider (`ChangeNotifier`) |
| Auth | Firebase Authentication (email and password) |
| Database | Cloud Firestore (`users`, `stories`, `favorites`) |
| Files | Firebase Storage (`stories/{storyId}.jpg`) |
| Places | Overpass API over `http` |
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
3. Enable **Authentication -> Email/Password**, create **Firestore Database**
   and enable **Storage**.
4. Publish the rules: paste `firestore.rules` and `storage.rules` into the
   console rules editors, or run
   `firebase deploy --only firestore:rules,storage`.
5. `flutter run`.

The Gradle side is already set up: `com.google.gms.google-services` version
4.4.4 is applied in `android/app/build.gradle.kts` and declared in
`android/settings.gradle.kts`.

## Folder structure

```
lib/
  main.dart              app start: Firebase init, providers
  app.dart               MaterialApp and theme
  models/                place.dart, story.dart, app_user.dart
  services/              Overpass, auth, stories, favourites, image storage
                         (each with an in-memory and a Firebase implementation)
  providers/             auth, discover, story, favourites, navigation
  screens/               auth_gate, splash, auth, main_shell, discover,
                         place_details, create_echo, profile
  widgets/               place card, category chips, search field, skeletons,
                         state views, story card, mystery spot dialog
  utils/                 colours, theme, category icons, date formatting
firestore.rules          Firestore security rules
storage.rules            Storage security rules
test/widget_test.dart    six widget tests
```

## What is stubbed, plainly

- Nothing in the UI is fake: every screen reads and writes through a real
  service.
- The only stand-ins are the **in-memory implementations** of the repository
  interfaces (`InMemoryAuthRepository`, `InMemoryStoryRepository`,
  `InMemoryFavoritesRepository`, `InMemoryImageStorage`). They exist so the
  screens can be tested without a network, and they are what the tests use.
  The app itself uses the Firebase versions.
