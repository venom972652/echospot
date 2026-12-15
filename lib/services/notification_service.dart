import 'package:firebase_messaging/firebase_messaging.dart';

import '../models/app_notification.dart';

/// The contract the app uses for push notifications.
///
/// [FirebaseNotificationService] talks to Firebase Cloud Messaging;
/// [InMemoryNotificationService] lets the tests run with no Firebase.
abstract class NotificationService {
  /// Asks the user for permission. Android 13 and newer show a system prompt.
  Future<bool> requestPermission();

  /// Whether the user has already allowed notifications.
  Future<bool> hasPermission();

  /// The device token that identifies this installation.
  Future<String?> currentToken();

  /// Fires when Firebase replaces the token (for example after a reinstall).
  Stream<String> get tokenChanges;

  /// Messages that arrive while the app is open.
  Stream<AppNotification> get foregroundMessages;
}

/// Firebase Cloud Messaging implementation.
class FirebaseNotificationService implements NotificationService {
  FirebaseNotificationService({FirebaseMessaging? messaging})
    : _messaging = messaging ?? FirebaseMessaging.instance;

  final FirebaseMessaging _messaging;

  @override
  Future<bool> requestPermission() async {
    final NotificationSettings settings = await _messaging.requestPermission();
    return settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;
  }

  @override
  Future<bool> hasPermission() async {
    final NotificationSettings settings =
        await _messaging.getNotificationSettings();
    return settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;
  }

  // The Firebase console's "Send test message" targets an FCM registration
  // token, which is what getToken() returns. The newer register()/onRegistered
  // API hands back a Firebase Installation ID instead, and on Android turning
  // that on disables the token API, so the token API is the right one here.
  @override
  // ignore: deprecated_member_use
  Future<String?> currentToken() => _messaging.getToken();

  @override
  // ignore: deprecated_member_use
  Stream<String> get tokenChanges => _messaging.onTokenRefresh;

  @override
  Stream<AppNotification> get foregroundMessages {
    // While the app is in the foreground Android does not show the system
    // notification by itself, so the app shows a banner instead.
    return FirebaseMessaging.onMessage.map((RemoteMessage message) {
      final RemoteNotification? notification = message.notification;
      return AppNotification(
        title: notification?.title ?? 'EchoSpot',
        body: notification?.body ?? '',
      );
    });
  }
}

/// A stand-in for tests: no permissions, no tokens, no messages.
class InMemoryNotificationService implements NotificationService {
  InMemoryNotificationService({this.permissionGranted = true, this.token});

  final bool permissionGranted;
  String? token;

  @override
  Future<bool> requestPermission() async => permissionGranted;

  @override
  Future<bool> hasPermission() async => permissionGranted;

  @override
  Future<String?> currentToken() async => token;

  @override
  Stream<String> get tokenChanges => const Stream<String>.empty();

  @override
  Stream<AppNotification> get foregroundMessages =>
      const Stream<AppNotification>.empty();
}
