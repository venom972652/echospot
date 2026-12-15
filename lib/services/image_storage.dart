/// Where a story image ended up.
///
/// Exactly one of the two fields is filled: [url] when the bytes went to a
/// remote bucket, [data] when they were compressed and embedded in the story
/// document itself.
class StoredImage {
  const StoredImage({this.url = '', this.data = ''});

  /// A download URL, used by the Firebase Storage implementation.
  final String url;

  /// A `data:image/jpeg;base64,...` string, used on the free Spark plan.
  final String data;

  bool get isEmpty => url.isEmpty && data.isEmpty;
}

/// Thrown when an image cannot be read or compressed, with a message that can
/// be shown to the user as it is.
class ImageStorageException implements Exception {
  const ImageStorageException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The contract for storing a story image and getting something back that the
/// story document can hold.
abstract class ImageStorage {
  Future<StoredImage> uploadStoryImage({
    required String userId,
    required String storyId,
    required String localPath,
    void Function(double progress)? onProgress,
  });
}

/// Keeps the picked file path as it is. Used by the tests and by anything that
/// runs without Firebase.
class InMemoryImageStorage implements ImageStorage {
  @override
  Future<StoredImage> uploadStoryImage({
    required String userId,
    required String storyId,
    required String localPath,
    void Function(double progress)? onProgress,
  }) async {
    for (final double step in <double>[0.25, 0.5, 0.75, 1]) {
      await Future<void>.delayed(const Duration(milliseconds: 120));
      onProgress?.call(step);
    }
    return StoredImage(url: localPath);
  }
}
