import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

/// Push messages through Firebase. Firebase is only started when the person turns an alert on, so the rest of the
/// app never depends on it.
abstract class PushService {
  /// Asks for permission to show notifications and returns this phone's token, or null if it was refused.
  Future<String?> enable();

  /// This phone's token if notifications are already allowed, else null. Never asks.
  Future<String?> currentToken();

  /// The `click_action` of each notification the person taps (the one that opened the app, then any later ones).
  Stream<String> taps();
}

class FirebasePushService implements PushService {
  Future<FirebaseMessaging> _messaging() async {
    if (Firebase.apps.isEmpty) await Firebase.initializeApp();
    return FirebaseMessaging.instance;
  }

  bool _allowed(NotificationSettings s) =>
      s.authorizationStatus == AuthorizationStatus.authorized || s.authorizationStatus == AuthorizationStatus.provisional;

  @override
  Future<String?> enable() async {
    final m = await _messaging();
    final settings = await m.requestPermission();
    // ignore: deprecated_member_use -- the replacement (register + onRegistered) is an event, not an answer
    return _allowed(settings) ? m.getToken() : null;
  }

  @override
  Stream<String> taps() async* {
    if (Firebase.apps.isEmpty) return;
    String? action(RemoteMessage? m) => m?.data['click_action'] as String?;
    final first = action(await FirebaseMessaging.instance.getInitialMessage());
    if (first != null) yield first;
    await for (final m in FirebaseMessaging.onMessageOpenedApp) {
      final a = action(m);
      if (a != null) yield a;
    }
  }

  @override
  Future<String?> currentToken() async {
    final m = await _messaging();
    // ignore: deprecated_member_use
    return _allowed(await m.getNotificationSettings()) ? m.getToken() : null;
  }
}
