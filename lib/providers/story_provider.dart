import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import '../models/place.dart';
import '../models/story.dart';
import '../services/image_storage.dart';
import '../services/story_repository.dart';

/// Holds the stories of each place the user opens, and the stories of the
/// signed in user.
///
/// Both lists come from Firestore snapshot streams, so a story written
/// anywhere shows up here without a refresh.
class StoryProvider extends ChangeNotifier {
  StoryProvider({
    StoryRepository? repository,
    ImageStorage? imageStorage,
  }) : _repository = repository ?? InMemoryStoryRepository(),
       _imageStorage = imageStorage ?? InMemoryImageStorage();

  final StoryRepository _repository;
  final ImageStorage _imageStorage;

  final Map<String, List<Story>> _byPlace = <String, List<Story>>{};
  final Map<String, StreamSubscription<List<Story>>> _placeSubscriptions =
      <String, StreamSubscription<List<Story>>>{};
  final Map<String, bool> _placeLoading = <String, bool>{};
  final Map<String, String> _placeErrors = <String, String>{};

  List<Story> _myStories = <Story>[];
  StreamSubscription<List<Story>>? _mySubscription;
  String? _watchingUserId;
  bool _myStoriesLoading = false;
  String? _myStoriesError;
  bool _disposed = false;

  List<Story> storiesFor(String placeId) =>
      List<Story>.unmodifiable(_byPlace[placeId] ?? const <Story>[]);

  bool isLoadingPlace(String placeId) => _placeLoading[placeId] ?? false;

  String? errorForPlace(String placeId) => _placeErrors[placeId];

  List<Story> get myStories => List<Story>.unmodifiable(_myStories);
  bool get isLoadingMyStories => _myStoriesLoading;
  String? get myStoriesError => _myStoriesError;

  /// Starts listening to the stories of one place. Safe to call from
  /// initState: a second call for the same place does nothing.
  void watchPlace(String placeId) {
    if (_placeSubscriptions.containsKey(placeId)) {
      return;
    }
    _placeLoading[placeId] = true;
    _placeErrors.remove(placeId);
    _placeSubscriptions[placeId] = _repository
        .watchStoriesForPlace(placeId)
        .listen(
          (List<Story> stories) {
            _byPlace[placeId] = stories;
            _placeLoading[placeId] = false;
            _placeErrors.remove(placeId);
            _notify();
          },
          onError: (Object error) {
            _placeLoading[placeId] = false;
            _placeErrors[placeId] = _loadError;
            _notify();
          },
        );
    _notify();
  }

  /// Drops the current stream for a place and listens again.
  Future<void> retryPlace(String placeId) async {
    await _placeSubscriptions.remove(placeId)?.cancel();
    _byPlace.remove(placeId);
    _placeErrors.remove(placeId);
    watchPlace(placeId);
  }

  /// Starts listening to the signed in user's stories.
  void watchUser(String userId) {
    if (_watchingUserId == userId && _mySubscription != null) {
      return;
    }
    _mySubscription?.cancel();
    _watchingUserId = userId;
    _myStoriesLoading = true;
    _myStoriesError = null;
    _mySubscription = _repository.watchStoriesForUser(userId).listen(
      (List<Story> stories) {
        _myStories = stories;
        _myStoriesLoading = false;
        _myStoriesError = null;
        _notify();
      },
      onError: (Object error) {
        _myStoriesLoading = false;
        _myStoriesError = _loadError;
        _notify();
      },
    );
    _notify();
  }

  Future<void> retryUser() async {
    final String? userId = _watchingUserId;
    if (userId == null) {
      return;
    }
    await _mySubscription?.cancel();
    _mySubscription = null;
    _watchingUserId = null;
    watchUser(userId);
  }

  /// Uploads the image (if one was picked) and saves the story.
  ///
  /// Returns the saved story. Throws when the upload or the save fails, so
  /// the Create screen can show the message. The lists update themselves
  /// through their streams.
  Future<Story> publish({
    required AppUser user,
    required Place place,
    required String title,
    required String description,
    String? imagePath,
    void Function(double progress)? onProgress,
  }) async {
    final String storyId = 'story-${DateTime.now().microsecondsSinceEpoch}';

    StoredImage image = const StoredImage();
    if (imagePath != null && imagePath.isNotEmpty) {
      image = await _imageStorage.uploadStoryImage(
        userId: user.uid,
        storyId: storyId,
        localPath: imagePath,
        onProgress: onProgress,
      );
    }

    final Story story = Story(
      storyId: storyId,
      userId: user.uid,
      username: user.username,
      placeId: place.id,
      placeName: place.name,
      title: title.trim(),
      description: description.trim(),
      imageUrl: image.url,
      imageData: image.data,
      createdAt: DateTime.now(),
    );

    return _repository.addStory(story);
  }

  static const String _loadError =
      'Could not load the stories. Check your connection and try again.';

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    for (final StreamSubscription<List<Story>> subscription
        in _placeSubscriptions.values) {
      subscription.cancel();
    }
    _mySubscription?.cancel();
    super.dispose();
  }
}
