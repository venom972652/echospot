import 'dart:async';
import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';

import 'image_storage.dart';

/// Firebase Storage implementation of [ImageStorage].
///
/// Images go to `stories/{storyId}.jpg` and the download URL is saved in the
/// story document.
class FirebaseImageStorage implements ImageStorage {
  FirebaseImageStorage({FirebaseStorage? storage})
    : _storage = storage ?? FirebaseStorage.instance;

  final FirebaseStorage _storage;

  @override
  Future<String> uploadStoryImage({
    required String storyId,
    required String localPath,
    void Function(double progress)? onProgress,
  }) async {
    final Reference reference = _storage
        .ref()
        .child('stories')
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
    return reference.getDownloadURL();
  }
}
