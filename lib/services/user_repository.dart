import 'package:cloud_firestore/cloud_firestore.dart';

/// The contract for keeping the extra fields on the user document.
abstract class UserRepository {
  /// Saves the device token, or removes it when [token] is null.
  Future<void> saveFcmToken(String userId, String? token);
}

/// Firestore implementation: writes `users/{uid}.fcmToken`.
class FirestoreUserRepository implements UserRepository {
  FirestoreUserRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  static const String collectionName = 'users';

  @override
  Future<void> saveFcmToken(String userId, String? token) async {
    await _firestore.collection(collectionName).doc(userId).set(
      <String, dynamic>{
        'fcmToken': token ?? FieldValue.delete(),
      },
      SetOptions(merge: true),
    );
  }
}

/// Keeps the token in memory, for tests.
class InMemoryUserRepository implements UserRepository {
  final Map<String, String?> tokens = <String, String?>{};

  @override
  Future<void> saveFcmToken(String userId, String? token) async {
    tokens[userId] = token;
  }
}
