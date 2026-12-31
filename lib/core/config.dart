/// Where the app talks to. Override per build: `--dart-define=API_BASE_URL=http://10.0.2.2:8000`
/// (10.0.2.2 is the host machine as seen from the Android emulator).
class AppConfig {
  /// Keep in sync with the version/build number in pubspec.yaml (used for once-per-version in-app review rules).
  static const appVersion = String.fromEnvironment('APP_VERSION', defaultValue: '1.0.0+21');
  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://astrodailyagpl-production.up.railway.app',
  );

  /// The Google OAuth *web* client id. The backend only accepts ID tokens issued for it, so the app asks Google for
  /// tokens for this audience (`serverClientId`). It is public by design. Override per build with
  /// `--dart-define=GOOGLE_SERVER_CLIENT_ID=...`.
  static const googleServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
    defaultValue: '1069476824745-37q7cv7r9i5gsf841c1ga5k8gbjhk6dh.apps.googleusercontent.com',
  );

  /// The name UPI apps show as the receiver of a Razorpay payment. The paywalls explain it (UpiReceiverNote).
  static const upiReceiver = 'Pulkit Loya';

  /// The public Terms and Privacy pages (served by the backend). Override per build with `--dart-define=LEGAL_BASE_URL=...`.
  static const legalBaseUrl = String.fromEnvironment('LEGAL_BASE_URL', defaultValue: '$apiBaseUrl/legal');
  static const termsUrl = '$legalBaseUrl/terms';
  static const privacyUrl = '$legalBaseUrl/privacy';
}
