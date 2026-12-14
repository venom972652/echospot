import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' as firebase;
import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import '../services/auth_repository.dart';
import '../services/firebase_auth_repository.dart';

/// Holds the session and turns Firebase errors into sentences a student can
/// show to a user.
class AuthProvider extends ChangeNotifier {
  AuthProvider({AuthRepository? repository})
    : _repository = repository ?? FirebaseAuthRepository() {
    _user = _repository.currentUser;
    _isInitializing = _user == null;
    _subscription = _repository.authStateChanges.listen((AppUser? user) {
      _user = user;
      _isInitializing = false;
      notifyListeners();
    });
  }

  final AuthRepository _repository;
  late final StreamSubscription<AppUser?> _subscription;

  AppUser? _user;
  bool _isInitializing = true;
  bool _isBusy = false;
  String? _errorMessage;

  AppUser? get currentUser => _user;
  bool get isSignedIn => _user != null;

  /// True while the saved session is being restored on launch.
  bool get isInitializing => _isInitializing;
  bool get isBusy => _isBusy;
  String? get errorMessage => _errorMessage;

  Future<void> signIn({required String email, required String password}) async {
    await _run(() => _repository.signIn(email: email, password: password));
  }

  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async {
    await _run(
      () => _repository.register(name: name, email: email, password: password),
    );
  }

  Future<void> signOut() async {
    await _run(_repository.signOut);
  }

  void clearError() {
    if (_errorMessage == null) {
      return;
    }
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> _run(Future<void> Function() action) async {
    _isBusy = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await action();
    } on firebase.FirebaseAuthException catch (error) {
      _errorMessage = friendlyAuthError(error);
    } on Exception catch (error) {
      _errorMessage = 'Something went wrong. Please try again. ($error)';
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}

/// Turns a Firebase error code into a clear sentence.
String friendlyAuthError(firebase.FirebaseAuthException error) {
  switch (error.code) {
    case 'wrong-password':
    case 'invalid-credential':
      return 'That password is not correct for this email.';
    case 'user-not-found':
      return 'There is no account with this email. Create one first.';
    case 'user-disabled':
      return 'This account has been disabled.';
    case 'email-already-in-use':
      return 'This email already has an account. Try signing in instead.';
    case 'weak-password':
      return 'That password is too weak. Use at least 6 characters.';
    case 'invalid-email':
      return 'That email address does not look right.';
    case 'too-many-requests':
      return 'Too many attempts. Wait a moment and try again.';
    case 'network-request-failed':
      return 'No internet connection. Check your network and try again.';
    case 'operation-not-allowed':
      return 'Email and password sign in is not enabled in Firebase yet.';
    default:
      return error.message ?? 'Sign in failed. Please try again.';
  }
}
