import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/providers.dart';

/// Password flows on the backend's existing endpoints
/// (`src/app/api/auth/*`). Sign-in itself lives in [SessionController].
class AuthRepository {
  AuthRepository(this._api);
  final ApiClient _api;

  /// Always answers the same way whether or not the account exists.
  Future<String?> requestReset({required String email}) async {
    final res = await _api.post('/api/auth/forgot-password', body: {
      'email': email.trim().toLowerCase(),
    });
    return res.message;
  }

  Future<String?> resetPassword({required String email, required String code, required String password, required String confirm}) async {
    final res = await _api.post('/api/auth/reset-password', body: {
      'email': email.trim().toLowerCase(),
      'code': code.trim(),
      'password': password,
      'confirmPassword': confirm,
    });
    return res.message;
  }

  /// Signs out every other device and re-issues this session's cookies.
  Future<String?> changePassword({required String current, required String password, required String confirm}) async {
    final res = await _api.post('/api/auth/change-password', body: {'currentPassword': current, 'password': password, 'confirmPassword': confirm});
    return res.message;
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) => AuthRepository(ref.watch(apiClientProvider)));

/// Mirrors PASSWORD_POLICY in `src/lib/auth/password.ts`.
class PasswordRules {
  static bool length(String p) => p.length >= 8;
  static bool upper(String p) => RegExp('[A-Z]').hasMatch(p);
  static bool lower(String p) => RegExp('[a-z]').hasMatch(p);
  static bool digit(String p) => RegExp(r'\d').hasMatch(p);
  static bool symbol(String p) => RegExp('[^A-Za-z0-9]').hasMatch(p);
  static bool strong(String p) => length(p) && upper(p) && lower(p) && digit(p) && symbol(p);
}
