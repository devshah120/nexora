import 'package:cookie_jar/cookie_jar.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Encrypted key/value store (Android Keystore-backed). Holds the session
/// cookies and the few settings the app keeps. Nothing sensitive ever goes to
/// plain SharedPreferences or to disk unencrypted.
class SecureStore {
  SecureStore([FlutterSecureStorage? storage]) : _s = storage ?? const FlutterSecureStorage();
  final FlutterSecureStorage _s;

  static const kServerUrl = 'server_url';
  static const kOnboarded = 'onboarded_v1';
  static const kSessionOnly = 'session_only';
  static const kLastEmail = 'last_email';

  Future<String?> read(String key) => _s.read(key: key);
  Future<void> write(String key, String value) => _s.write(key: key, value: value);
  Future<void> delete(String key) => _s.delete(key: key);

  Future<bool> flag(String key) async => (await read(key)) == '1';
  Future<void> setFlag(String key, bool on) => on ? write(key, '1') : delete(key);
}

/// `cookie_jar` storage backend that keeps the cookie index in encrypted
/// storage, so the httpOnly access and refresh cookies the backend issues
/// never touch disk in the clear.
class SecureCookieStorage implements Storage {
  SecureCookieStorage(this._store);
  final SecureStore _store;
  static const _prefix = 'cookies.';

  @override
  Future<void> init(bool persistSession, bool ignoreExpires) async {}

  @override
  Future<String?> read(String key) => _store.read('$_prefix$key');

  @override
  Future<void> write(String key, String value) => _store.write('$_prefix$key', value);

  @override
  Future<void> delete(String key) => _store.delete('$_prefix$key');

  @override
  Future<void> deleteAll(List<String> keys) async {
    for (final k in keys) {
      await _store.delete('$_prefix$k');
    }
  }
}
