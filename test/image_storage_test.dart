import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:echospot/services/compressed_image_storage.dart';
import 'package:echospot/services/image_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;

void main() {
  test('a large photo is compressed into a data string that fits Firestore', () async {
    // A noisy 2000x1500 photo compresses badly, which is the worst case.
    final image.Image big = image.Image(width: 2000, height: 1500);
    for (int x = 0; x < big.width; x += 3) {
      for (int y = 0; y < big.height; y += 3) {
        big.setPixelRgb(x, y, x % 255, y % 255, (x + y) % 255);
      }
    }

    final Directory directory = await Directory.systemTemp.createTemp(
      'echospot_test',
    );
    final File file = File('${directory.path}/photo.jpg');
    await file.writeAsBytes(image.encodeJpg(big, quality: 95));

    final List<double> progress = <double>[];
    const CompressedImageStorage storage = CompressedImageStorage();
    final StoredImage stored = await storage.uploadStoryImage(
      userId: 'demo-user',
      storyId: 'story-1',
      localPath: file.path,
      onProgress: progress.add,
    );

    expect(stored.data.startsWith('data:image/jpeg;base64,'), isTrue);
    expect(stored.data.length, lessThan(700100));
    expect(stored.url, isEmpty);
    expect(progress.last, 1);

    final Uint8List bytes = base64Decode(stored.data.split(',').last);
    final image.Image? decoded = image.decodeImage(bytes);
    expect(decoded, isNotNull);
    expect(decoded!.width <= 1024 && decoded.height <= 1024, isTrue);

    await directory.delete(recursive: true);
  });

  test('a file that is not an image gives a readable error', () async {
    final Directory directory = await Directory.systemTemp.createTemp(
      'echospot_test',
    );
    final File file = File('${directory.path}/notes.txt');
    await file.writeAsString('not a photo');

    const CompressedImageStorage storage = CompressedImageStorage();
    await expectLater(
      storage.uploadStoryImage(
        userId: 'demo-user',
        storyId: 'story-1',
        localPath: file.path,
      ),
      throwsA(isA<ImageStorageException>()),
    );

    await directory.delete(recursive: true);
  });
}
