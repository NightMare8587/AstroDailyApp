import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'dhruv_push.dart';

typedef PushTap = ({String action, String? campaign});

/// Push messages through Firebase. Firebase is only started when the person turns an alert on, so the rest of the
/// app never depends on it.
/// A message that arrives while the app is open (Android shows nothing for those by itself).
class ForegroundPush {
  const ForegroundPush({required this.title, required this.body, this.action, this.campaign, this.dhruv});
  final String title, body;
  final String? action; // the click_action, if any
  final String? campaign;
  final DhruvPush? dhruv;
}

abstract class PushService {
  /// Asks for permission to show notifications and returns this phone's token, or null if it was refused.
  Future<String?> enable({required void Function(bool granted) onPermission});

  Future<bool> notificationsAllowed();

  /// This phone's token if notifications are already allowed, else null. Never asks.
  Future<String?> currentToken();

  /// The action and campaign of each tapped notification, starting with the one that opened the app.
  Stream<PushTap> taps();

  /// Messages that arrive while the app is open, so the app can show them itself.
  Stream<ForegroundPush> foreground();
}

class FirebasePushService implements PushService {
  Future<FirebaseMessaging> _messaging() async {
    if (Firebase.apps.isEmpty) await Firebase.initializeApp();
    return FirebaseMessaging.instance;
  }

  bool _allowed(NotificationSettings s) =>
      s.authorizationStatus == AuthorizationStatus.authorized || s.authorizationStatus == AuthorizationStatus.provisional;

  @override
  Future<String?> enable({required void Function(bool granted) onPermission}) async {
    final m = await _messaging();
    final granted = _allowed(await m.requestPermission());
    onPermission(granted);
    // ignore: deprecated_member_use -- the replacement (register + onRegistered) is an event, not an answer
    return granted ? m.getToken() : null;
  }

  @override
  Stream<PushTap> taps() async* {
    if (Firebase.apps.isEmpty) return;
    PushTap? tap(RemoteMessage? m) {
      final action = m?.data['click_action'];
      if (action is! String) return null;
      return (action: action, campaign: _campaign(m));
    }

    final first = tap(await FirebaseMessaging.instance.getInitialMessage());
    if (first != null) yield first;
    await for (final m in FirebaseMessaging.onMessageOpenedApp) {
      final a = tap(m);
      if (a != null) yield a;
    }
  }

  String? _campaign(RemoteMessage? m) {
    final campaign = m?.data['campaign'];
    return campaign is String ? campaign : null;
  }

  @override
  Stream<ForegroundPush> foreground() async* {
    await _messaging();
    await for (final m in FirebaseMessaging.onMessage) {
      final dhruv = parseDhruvPush(m.data);
      if (dhruv != null) {
        yield ForegroundPush(title: 'Dhruv', body: dhruv.body, dhruv: dhruv);
        continue;
      }
      final n = m.notification;
      if (n == null || (n.title ?? '').isEmpty) continue;
      yield ForegroundPush(title: n.title!, body: n.body ?? '', action: m.data['click_action'] as String?, campaign: _campaign(m));
    }
  }

  @override
  Future<bool> notificationsAllowed() async =>
      _allowed(await (await _messaging()).getNotificationSettings());

  @override
  Future<String?> currentToken() async {
    final m = await _messaging();
    // ignore: deprecated_member_use
    return _allowed(await m.getNotificationSettings()) ? m.getToken() : null;
  }
}
