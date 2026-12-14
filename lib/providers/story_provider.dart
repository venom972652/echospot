import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import '../models/place.dart';
import '../models/story.dart';
import '../services/image_storage.dart';
import '../services/story_repository.dart';

/// Holds the stories of one place and the stories of the signed in user, and
/// runs the publish flow (upload the image, then save the story).
class StoryProvider extends ChangeNotifier {
  StoryProvider({
    StoryRepository? repository,
    ImageStorage? imageStorage,
  }) : _repository = repository ?? InMemoryStoryRepository(),
       _imageStorage = imageStorage ?? InMemoryImageStorage();

  final StoryRepository _repository;
  final ImageStorage _imageStorage;

  final Map<String, List<Story>> _byPlace = <String, List<Story>>{};
  final Map<String, bool> _placeLoading = <String, bool>{};
  List<Story> _myStories = <Story>[];
  bool _myStoriesLoading = false;

  List<Story> storiesFor(String placeId) =>
      List<Story>.unmodifiable(_byPlace[placeId] ?? const <Story>[]);

  bool isLoadingPlace(String placeId) => _placeLoading[placeId] ?? false;

  List<Story> get myStories => List<Story>.unmodifiable(_myStories);
  bool get isLoadingMyStories => _myStoriesLoading;

  Future<void> loadForPlace(String placeId) async {
    _placeLoading[placeId] = true;
    notifyListeners();
    try {
      _byPlace[placeId] = await _repository.storiesForPlace(placeId);
    } finally {
      _placeLoading[placeId] = false;
      notifyListeners();
    }
  }

  Future<void> loadForUser(String userId) async {
    _myStoriesLoading = true;
    notifyListeners();
    try {
      _myStories = await _repository.storiesForUser(userId);
    } finally {
      _myStoriesLoading = false;
      notifyListeners();
    }
  }

  /// Uploads the image (if one was picked) and saves the story.
  ///
  /// Returns the saved story. Throws when the upload or the save fails, so
  /// the Create screen can show the message.
  Future<Story> publish({
    required AppUser user,
    required Place place,
    required String title,
    required String description,
    String? imagePath,
    void Function(double progress)? onProgress,
  }) async {
    final String storyId = 'story-${DateTime.now().microsecondsSinceEpoch}';

    String imageUrl = '';
    if (imagePath != null && imagePath.isNotEmpty) {
      imageUrl = await _imageStorage.uploadStoryImage(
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
      imageUrl: imageUrl,
      createdAt: DateTime.now(),
    );

    final Story saved = await _repository.addStory(story);
    _byPlace[place.id] = await _repository.storiesForPlace(place.id);
    _myStories = await _repository.storiesForUser(user.uid);
    notifyListeners();
    return saved;
  }
}
