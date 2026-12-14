import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase;

import '../models/app_user.dart';
import 'auth_repository.dart';

/// Firebase Authentication, plus the `users` document written on register.
class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({
    firebase.FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  }) : _auth = auth ?? firebase.FirebaseAuth.instance,
       _firestore = firestore ?? FirebaseFirestore.instance;

  final firebase.FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  /// Collection name from the project spec.
  static const String usersCollection = 'users';

  @override
  AppUser? get currentUser => _toAppUser(_auth.currentUser);

  @override
  Stream<AppUser?> get authStateChanges =>
      _auth.authStateChanges().map(_toAppUser);

  @override
  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  @override
  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final firebase.UserCredential credential = await _auth
        .createUserWithEmailAndPassword(
          email: email.trim(),
          password: password,
        );

    final firebase.User? user = credential.user;
    if (user == null) {
      throw StateError('The account was created but no user came back.');
    }

    await user.updateDisplayName(name.trim());

    // users/{uid}: uid, name and createdAt, as the spec asks.
    await _firestore.collection(usersCollection).doc(user.uid).set(
      <String, dynamic>{
        'uid': user.uid,
        'name': name.trim(),
        'email': email.trim(),
        'createdAt': FieldValue.serverTimestamp(),
      },
    );
  }

  @override
  Future<void> signOut() => _auth.signOut();

  AppUser? _toAppUser(firebase.User? user) {
    if (user == null) {
      return null;
    }
    final String email = user.email ?? '';
    final String name = (user.displayName ?? '').trim();
    return AppUser(
      uid: user.uid,
      email: email,
      username: name.isEmpty ? _nameFromEmail(email) : name,
    );
  }

  String _nameFromEmail(String email) {
    if (email.isEmpty) {
      return 'Explorer';
    }
    final String beforeAt = email.split('@').first;
    if (beforeAt.isEmpty) {
      return 'Explorer';
    }
    return beforeAt[0].toUpperCase() + beforeAt.substring(1);
  }
}
