import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/story.dart';
import 'story_repository.dart';

/// Firestore implementation of [StoryRepository] (collection `stories`).
class FirestoreStoryRepository implements StoryRepository {
  FirestoreStoryRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  static const String collectionName = 'stories';

  CollectionReference<Map<String, dynamic>> get _stories =>
      _firestore.collection(collectionName);

  @override
  Future<List<Story>> storiesForPlace(String placeId) async {
    final QuerySnapshot<Map<String, dynamic>> snapshot = await _stories
        .where('placeId', isEqualTo: placeId)
        .get();
    return _toStories(snapshot);
  }

  @override
  Future<List<Story>> storiesForUser(String userId) async {
    final QuerySnapshot<Map<String, dynamic>> snapshot = await _stories
        .where('userId', isEqualTo: userId)
        .get();
    return _toStories(snapshot);
  }

  @override
  Future<Story> addStory(Story story) async {
    await _stories.doc(story.storyId).set(<String, dynamic>{
      ...story.toJson(),
      // The server time is the real timestamp; the client one is a fallback.
      'createdAt': FieldValue.serverTimestamp(),
    });
    return story;
  }

  List<Story> _toStories(QuerySnapshot<Map<String, dynamic>> snapshot) {
    final List<Story> stories = snapshot.docs
        .map((QueryDocumentSnapshot<Map<String, dynamic>> doc) {
          final Map<String, dynamic> data = doc.data();
          final Object? createdAt = data['createdAt'];
          return Story.fromJson(<String, dynamic>{
            ...data,
            'createdAt': createdAt is Timestamp
                ? createdAt.toDate().toIso8601String()
                : createdAt,
          });
        })
        .toList();

    stories.sort((Story a, Story b) => b.createdAt.compareTo(a.createdAt));
    return stories;
  }
}
