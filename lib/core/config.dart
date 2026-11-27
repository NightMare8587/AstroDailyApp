/// Where the app talks to. Override per build: `--dart-define=API_BASE_URL=http://10.0.2.2:8000`
/// (10.0.2.2 is the host machine as seen from the Android emulator).
class AppConfig {
  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://astrodailyagpl-production.up.railway.app',
  );
}
