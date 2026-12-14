/// The contract for uploading a story image and getting a URL back.
///
/// Phase 4 adds `FirebaseImageStorage` using Firebase Storage
/// (`stories/{storyId}.jpg`); the Create screen does not change when it lands.
abstract class ImageStorage {
  /// Returns the URL that will be saved in the story document.
  Future<String> uploadStoryImage({
    required String storyId,
    required String localPath,
    void Function(double progress)? onProgress,
  });
}

/// Pretends to upload: reports progress and returns the local file path, so
/// the image still shows up in the app while everything is in memory.
class InMemoryImageStorage implements ImageStorage {
  @override
  Future<String> uploadStoryImage({
    required String storyId,
    required String localPath,
    void Function(double progress)? onProgress,
  }) async {
    for (final double step in <double>[0.25, 0.5, 0.75, 1]) {
      await Future<void>.delayed(const Duration(milliseconds: 120));
      onProgress?.call(step);
    }
    return localPath;
  }
}
