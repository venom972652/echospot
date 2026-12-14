import '../models/story.dart';

/// The contract the screens use to read and write stories.
///
/// Phase 4 adds a Firestore implementation (collection `stories`, live
/// streams); the screens do not change when it lands.
abstract class StoryRepository {
  Future<List<Story>> storiesForPlace(String placeId);

  Future<List<Story>> storiesForUser(String userId);

  Future<Story> addStory(Story story);
}

/// Keeps stories in memory only, so the screens are usable and testable
/// before Firestore exists. Everything is lost when the app restarts.
class InMemoryStoryRepository implements StoryRepository {
  InMemoryStoryRepository({List<Story>? stories})
    : _stories = <Story>[...?stories];

  final List<Story> _stories;

  @override
  Future<List<Story>> storiesForPlace(String placeId) async {
    final List<Story> matches = _stories
        .where((Story story) => story.placeId == placeId)
        .toList();
    matches.sort(
      (Story a, Story b) => b.createdAt.compareTo(a.createdAt),
    );
    return matches;
  }

  @override
  Future<List<Story>> storiesForUser(String userId) async {
    final List<Story> matches = _stories
        .where((Story story) => story.userId == userId)
        .toList();
    matches.sort(
      (Story a, Story b) => b.createdAt.compareTo(a.createdAt),
    );
    return matches;
  }

  @override
  Future<Story> addStory(Story story) async {
    _stories.add(story);
    return story;
  }
}
