import 'dart:async';

import '../models/app_user.dart';

/// The contract the screens use for authentication.
///
/// [FirebaseAuthRepository] implements it with Firebase Authentication;
/// [InMemoryAuthRepository] keeps the app usable in tests and on machines
/// without Firebase.
abstract class AuthRepository {
  AppUser? get currentUser;

  /// Fires when the session is restored on launch, signed in or signed out.
  Stream<AppUser?> get authStateChanges;

  Future<void> signIn({required String email, required String password});

  Future<void> register({
    required String name,
    required String email,
    required String password,
  });

  Future<void> signOut();
}

/// Keeps the account in memory only. Used by the tests.
class InMemoryAuthRepository implements AuthRepository {
  InMemoryAuthRepository({AppUser? user}) : _user = user ?? demoUser {
    _controller = StreamController<AppUser?>.broadcast();
  }

  static const AppUser demoUser = AppUser(
    uid: 'demo-user',
    email: 'omar@echospot.app',
    username: 'Omar',
  );

  late final StreamController<AppUser?> _controller;
  AppUser? _user;

  @override
  AppUser? get currentUser => _user;

  @override
  Stream<AppUser?> get authStateChanges => _controller.stream;

  @override
  Future<void> signIn({required String email, required String password}) async {
    _user = AppUser(uid: 'demo-user', email: email, username: 'Omar');
    _controller.add(_user);
  }

  @override
  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async {
    _user = AppUser(uid: 'demo-user', email: email, username: name);
    _controller.add(_user);
  }

  @override
  Future<void> signOut() async {
    _user = null;
    _controller.add(null);
  }
}
