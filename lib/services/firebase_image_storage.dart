import 'dart:async';
import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';

import 'image_storage.dart';

/// Firebase Storage implementation of [ImageStorage].
///
/// NEEDS THE BLAZE PLAN. Firebase Storage is a paid feature: on the free Spark
/// plan every upload is rejected, which is why the app ships with
/// [CompressedImageStorage] instead. To switch back after upgrading, set
/// `useFirebaseStorage = true` in main.dart; nothing else has to change.
///
/// Images go to `stories/{uid}/{storyId}.jpg` and the download URL is saved in
/// the story document. The uid in the path is what the Storage rules check.
class FirebaseImageStorage implements ImageStorage {
  FirebaseImageStorage({FirebaseStorage? storage})
    : _storage = storage ?? FirebaseStorage.instance;

  final FirebaseStorage _storage;

  @override
  Future<StoredImage> uploadStoryImage({
    required String userId,
    required String storyId,
    required String localPath,
    void Function(double progress)? onProgress,
  }) async {
    final Reference reference = _storage
        .ref()
        .child('stories')
        .child(userId)
        .child('$storyId.jpg');

    final UploadTask task = reference.putFile(
      File(localPath),
      SettableMetadata(contentType: 'image/jpeg'),
    );

    final StreamSubscription<TaskSnapshot> progressSubscription = task
        .snapshotEvents
        .listen((TaskSnapshot snapshot) {
          if (snapshot.totalBytes > 0) {
            onProgress?.call(
              snapshot.bytesTransferred / snapshot.totalBytes,
            );
          }
        });

    try {
      await task;
    } finally {
      await progressSubscription.cancel();
    }

    onProgress?.call(1);
    return StoredImage(url: await reference.getDownloadURL());
  }
}
