import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/app_notification.dart';
import '../models/app_user.dart';
import '../services/notification_service.dart';
import '../services/user_repository.dart';

/// Handles push notifications: the permission, the device token, and saving
/// that token on the user document so a message can be sent to this phone.
class NotificationProvider extends ChangeNotifier {
  NotificationProvider({
    NotificationService? service,
    UserRepository? users,
  }) : _service = service ?? FirebaseNotificationService(),
       _users = users ?? FirestoreUserRepository();

  final NotificationService _service;
  final UserRepository _users;

  StreamSubscription<String>? _tokenSubscription;
  String? _userId;
  String? _token;
  bool _isEnabled = false;
  bool _isBusy = false;
  String? _errorMessage;
  bool _disposed = false;

  String? get token => _token;
  bool get isEnabled => _isEnabled;
  bool get isBusy => _isBusy;
  String? get errorMessage => _errorMessage;

  /// Messages that arrive while the app is open; the shell shows them as a
  /// banner because Android does not display them itself in that state.
  Stream<AppNotification> get foregroundMessages =>
      _service.foregroundMessages;

  /// Called once the user is signed in: reads the current token and keeps it
  /// up to date on the user document.
  Future<void> syncForUser(AppUser? user) async {
    _userId = user?.uid;

    if (user == null) {
      _token = null;
      _isEnabled = false;
      await _tokenSubscription?.cancel();
      _tokenSubscription = null;
      _notify();
      return;
    }

    _tokenSubscription ??= _service.tokenChanges.listen((String token) {
      _token = token;
      _saveToken(token);
      _notify();
    });

    final String? token = await _service.currentToken();
    _token = token;
    if (token != null) {
      // A token exists, but notifications only count as on once the user has
      // actually allowed them.
      _isEnabled = await _service.hasPermission();
      await _saveToken(token);
    }
    _notify();
  }

  /// Asks for permission and registers this device.
  Future<void> enable() async {
    final String? userId = _userId;
    if (userId == null) {
      return;
    }

    _isBusy = true;
    _errorMessage = null;
    _notify();

    try {
      final bool granted = await _service.requestPermission();
      if (!granted) {
        _errorMessage =
            'Notifications are still off. Allow them for EchoSpot in the '
            'phone settings, then try again.';
        _isEnabled = false;
        return;
      }

      final String? token = await _service.currentToken();
      if (token == null || token.isEmpty) {
        _errorMessage =
            'Android did not give a device token yet. Try again in a moment.';
        return;
      }

      _token = token;
      _isEnabled = true;
      await _saveToken(token);
    } on Exception catch (error) {
      _errorMessage = 'Could not turn on notifications. ($error)';
    } finally {
      _isBusy = false;
      _notify();
    }
  }

  /// Removes the token from the user document, so this phone stops receiving.
  Future<void> disable() async {
    final String? userId = _userId;
    if (userId == null) {
      return;
    }

    _isBusy = true;
    _notify();
    try {
      await _users.saveFcmToken(userId, null);
      _isEnabled = false;
    } on Exception catch (error) {
      _errorMessage = 'Could not turn off notifications. ($error)';
    } finally {
      _isBusy = false;
      _notify();
    }
  }

  void clearError() {
    if (_errorMessage == null) {
      return;
    }
    _errorMessage = null;
    _notify();
  }

  Future<void> _saveToken(String token) async {
    final String? userId = _userId;
    if (userId == null) {
      return;
    }
    try {
      await _users.saveFcmToken(userId, token);
    } on Exception {
      // The token stays in memory; the next sync tries again.
    }
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _tokenSubscription?.cancel();
    super.dispose();
  }
}
