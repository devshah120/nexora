/// Build-time configuration.
///
/// The backend URL comes from `--dart-define=NEXORA_API_URL=https://erp.example.com`
/// (see README). It is fixed per build; the app has no in-app server picker.
abstract final class AppConfig {
  static const appName = 'NEXORA';
  static const company = 'BondByte';
  static const packageId = 'com.bondbyte.nexora';

  /// Keep in step with `version:` in pubspec.yaml.
  static const version = '1.3.1';

  /// Default server. The Android emulator reaches the host's `next dev` on 10.0.2.2.
  static const defaultApiUrl = String.fromEnvironment('NEXORA_API_URL', defaultValue: 'http://10.0.2.2:3000');

  static const connectTimeout = Duration(seconds: 15);
  static const receiveTimeout = Duration(seconds: 45);
}
