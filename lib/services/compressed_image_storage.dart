import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as image;

import 'image_storage.dart';

/// Compresses the picked photo on the device and returns it as a base64 data
/// string, so the story document can hold the picture itself.
///
/// This is the implementation used by the app on the free Spark plan, where
/// Firebase Storage is not available. The image is turned into a JPEG with a
/// maximum edge of [maxEdge] pixels and a quality of [quality], then shrunk
/// until the encoded text fits well inside the 1 MB Firestore document limit.
class CompressedImageStorage implements ImageStorage {
  const CompressedImageStorage({
    this.maxEdge = 1024,
    this.quality = 70,
    this.maxBase64Length = 700000,
  });

  final int maxEdge;
  final int quality;

  /// The longest base64 string we accept. 700 000 characters is about 512 KB
  /// of image, comfortably below the 1 MB document limit.
  final int maxBase64Length;

  @override
  Future<StoredImage> uploadStoryImage({
    required String userId,
    required String storyId,
    required String localPath,
    void Function(double progress)? onProgress,
  }) async {
    onProgress?.call(0.1);

    final File file = File(localPath);
    if (!await file.exists()) {
      throw const ImageStorageException(
        'That photo could not be opened. Pick it again.',
      );
    }

    final Uint8List bytes = await file.readAsBytes();
    onProgress?.call(0.3);

    final image.Image? decoded = image.decodeImage(bytes);
    if (decoded == null) {
      throw const ImageStorageException(
        'That file is not a photo EchoSpot can read.',
      );
    }

    // Phone cameras store the rotation as metadata; without this the picture
    // can appear sideways once it is re-encoded.
    image.Image working = image.bakeOrientation(decoded);
    onProgress?.call(0.5);

    int edge = maxEdge;
    int currentQuality = quality;
    Uint8List encoded = _encode(working, edge, currentQuality);

    while (encoded.length * 4 ~/ 3 > maxBase64Length) {
      if (currentQuality > 45) {
        currentQuality -= 10;
      } else if (edge > 480) {
        edge = (edge * 0.8).round();
        currentQuality = quality;
      } else {
        break;
      }
      encoded = _encode(working, edge, currentQuality);
    }

    onProgress?.call(0.85);

    final String data = 'data:image/jpeg;base64,${base64Encode(encoded)}';
    if (data.length > maxBase64Length + 40) {
      throw const ImageStorageException(
        'That photo is too large to save. Try a smaller one.',
      );
    }

    onProgress?.call(1);
    return StoredImage(data: data);
  }

  Uint8List _encode(image.Image source, int maxEdgePixels, int jpegQuality) {
    final int longestSide = source.width > source.height
        ? source.width
        : source.height;

    final image.Image resized = longestSide <= maxEdgePixels
        ? source
        : image.copyResize(
            source,
            width: source.width >= source.height ? maxEdgePixels : null,
            height: source.height > source.width ? maxEdgePixels : null,
            interpolation: image.Interpolation.average,
          );

    return image.encodeJpg(resized, quality: jpegQuality);
  }
}
