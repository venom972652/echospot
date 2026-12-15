/// One community story ("echo") about a place.
///
/// The fields match the Firestore document described in the project spec, so
/// [toJson] can be written to Firestore unchanged in phase 4.
class Story {
  const Story({
    required this.storyId,
    required this.userId,
    required this.username,
    required this.placeId,
    required this.placeName,
    required this.title,
    required this.description,
    this.imageUrl = '',
    this.imageData = '',
    required this.createdAt,
  });

  final String storyId;
  final String userId;
  final String username;
  final String placeId;
  final String placeName;
  final String title;
  final String description;
  /// A download URL, filled when the image lives in Firebase Storage.
  final String imageUrl;

  /// A `data:image/jpeg;base64,...` string, filled when the image is embedded
  /// in this document (the free Spark plan path).
  final String imageData;

  final DateTime createdAt;

  bool get hasImage =>
      imageUrl.trim().isNotEmpty || imageData.trim().isNotEmpty;

  factory Story.fromJson(Map<String, dynamic> json) {
    final Object? createdAt = json['createdAt'];
    return Story(
      storyId: json['storyId'] as String? ?? '',
      userId: json['userId'] as String? ?? '',
      username: json['username'] as String? ?? '',
      placeId: json['placeId'] as String? ?? '',
      placeName: json['placeName'] as String? ?? '',
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      imageUrl: json['imageUrl'] as String? ?? '',
      imageData: json['imageData'] as String? ?? '',
      createdAt: createdAt is DateTime
          ? createdAt
          : DateTime.tryParse(createdAt?.toString() ?? '') ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'storyId': storyId,
      'userId': userId,
      'username': username,
      'placeId': placeId,
      'placeName': placeName,
      'title': title,
      'description': description,
      'imageUrl': imageUrl,
      'imageData': imageData,
      'createdAt': createdAt.toIso8601String(),
    };
  }
}
