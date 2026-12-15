import 'package:cookie_jar/cookie_jar.dart';
import 'package:nexora/core/network/api_client.dart';
import 'package:nexora/core/storage/secure_store.dart';

/// In-memory stand-in for the Keystore-backed store (no platform channel).
class MemoryStore extends SecureStore {
  final Map<String, String> data = {};

  @override
  Future<String?> read(String key) async => data[key];

  @override
  Future<void> write(String key, String value) async => data[key] = value;

  @override
  Future<void> delete(String key) async => data.remove(key);
}

ApiClient testApi() => ApiClient(baseUrl: 'https://erp.test', cookieJar: CookieJar());
