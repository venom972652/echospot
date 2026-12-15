import 'dart:async';

import '../models/story.dart';

/// The contract the screens use to read and write stories.
///
/// Reads are streams, so a story saved by one phone appears on another one
/// without a refresh. [FirestoreStoryRepository] backs this with Firestore
/// snapshots; [InMemoryStoryRepository] keeps the app usable in tests.
abstract class StoryRepository {
  Stream<List<Story>> watchStoriesForPlace(String placeId);

  Stream<List<Story>> watchStoriesForUser(String userId);

  Future<Story> addStory(Story story);
}

/// Keeps stories in memory only. Every listener is notified when a story is
/// added, which mirrors what the Firestore snapshot stream does.
class InMemoryStoryRepository implements StoryRepository {
  InMemoryStoryRepository({List<Story>? stories})
    : _stories = <Story>[...?stories];

  final List<Story> _stories;
  final StreamController<void> _changes = StreamController<void>.broadcast();

  @override
  Stream<List<Story>> watchStoriesForPlace(String placeId) async* {
    yield _forPlace(placeId);
    await for (final void _ in _changes.stream) {
      yield _forPlace(placeId);
    }
  }

  @override
  Stream<List<Story>> watchStoriesForUser(String userId) async* {
    yield _forUser(userId);
    await for (final void _ in _changes.stream) {
      yield _forUser(userId);
    }
  }

  @override
  Future<Story> addStory(Story story) async {
    _stories.add(story);
    _changes.add(null);
    return story;
  }

  List<Story> _forPlace(String placeId) {
    final List<Story> matches = _stories
        .where((Story story) => story.placeId == placeId)
        .toList();
    matches.sort((Story a, Story b) => b.createdAt.compareTo(a.createdAt));
    return matches;
  }

  List<Story> _forUser(String userId) {
    final List<Story> matches = _stories
        .where((Story story) => story.userId == userId)
        .toList();
    matches.sort((Story a, Story b) => b.createdAt.compareTo(a.createdAt));
    return matches;
  }
}
