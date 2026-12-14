/// The signed in user.
///
/// Phase 2 fills this from Firebase Authentication; until then it comes from
/// the in-memory [AuthRepository].
class AppUser {
  const AppUser({
    required this.uid,
    required this.email,
    required this.username,
  });

  final String uid;
  final String email;
  final String username;

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      uid: json['uid'] as String? ?? '',
      email: json['email'] as String? ?? '',
      username: json['username'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'uid': uid,
      'email': email,
      'username': username,
    };
  }

  /// The first letter of the name, used for the avatar circle.
  String get initial {
    final String name = username.trim();
    return name.isEmpty ? '?' : name.substring(0, 1).toUpperCase();
  }
}
