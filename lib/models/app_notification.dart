/// One notification, reduced to what the app shows on screen.
///
/// Firebase Cloud Messaging delivers a [RemoteMessage]; the app keeps only the
/// title and the body so the UI does not depend on the messaging package.
class AppNotification {
  const AppNotification({required this.title, required this.body});

  final String title;
  final String body;

  bool get isEmpty => title.isEmpty && body.isEmpty;
}
