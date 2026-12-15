import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../network/api_client.dart';
import '../network/api_exception.dart';
import '../providers.dart';
import '../storage/secure_store.dart';
import 'me.dart';

sealed class SessionState {
  const SessionState();
}

/// Still finding out (splash).
class SessionUnknown extends SessionState {
  const SessionUnknown();
}

class SignedOut extends SessionState {
  const SignedOut([this.notice]);

  /// Shown on the sign-in screen, e.g. "Your session expired".
  final String? notice;
}

/// The server could not be reached on launch. The stored session is kept;
/// the splash offers a retry instead of signing the user out.
class SessionUnreachable extends SessionState {
  const SessionUnreachable(this.message);
  final String message;
}

class SignedIn extends SessionState {
  const SignedIn(this.me);
  final Me me;
}

/// Owns the signed-in session: restore on launch, sign in, sign out, and
/// reacting when the API client reports the session is gone.
class SessionController extends Notifier<SessionState> {
  late ApiClient _api;
  late SecureStore _store;

  @override
  SessionState build() {
    _api = ref.watch(apiClientProvider);
    _store = ref.watch(secureStoreProvider);
    _api.onAuthLost = _onAuthLost;
    return const SessionUnknown();
  }

  Me? get me => switch (state) {
        SignedIn(:final me) => me,
        _ => null,
      };

  void _onAuthLost(AuthLoss reason) {
    switch (reason) {
      case AuthLoss.sessionExpired:
        if (state is SignedIn) {
          _api.clearSession();
          state = const SignedOut('Your session expired. Sign in again to continue.');
        }
      case AuthLoss.passwordChangeRequired:
        // The router sends a signed-in user with mustChangePassword to the
        // change-password screen; reload so the flag is current.
        reload();
    }
  }

  /// Splash: resume the stored session if it is still valid.
  Future<void> restore() async => apply(await check());

  /// Works out the session without publishing it, so the splash can finish
  /// its animation before the router moves on.
  Future<SessionState> check() async {
    try {
      return SignedIn(await _loadMe());
    } on ApiException catch (e) {
      return e.isNetwork ? SessionUnreachable(e.message) : const SignedOut();
    } catch (_) {
      return const SignedOut();
    }
  }

  void apply(SessionState next) => state = next;

  Future<void> reload() async {
    try {
      state = SignedIn(await _loadMe());
    } on ApiException catch (e) {
      if (e.isUnauthorized) state = const SignedOut('Your session expired. Sign in again to continue.');
    }
  }

  Future<Me> _loadMe() async {
    var me = Me.fromJson(await _api.getJson('/api/auth/me'));
    if (me.stale) {
      // The role, permissions or products changed since sign-in: rotate the
      // token so the server-side checks see the new rights, then reload.
      if (await _api.refreshSession()) {
        me = Me.fromJson(await _api.getJson('/api/auth/me'));
      }
    }
    return me;
  }

  /// `POST /api/auth/login`. Throws [ApiException] with the backend's code.
  Future<void> signIn({required String email, required String password, required bool remember}) async {
    final res = await _api.post('/api/auth/login', body: {
      'email': email.trim().toLowerCase(),
      'password': password,
      'rememberMe': remember,
    });
    if (res.json['superAdmin'] == true) {
      await _api.post('/api/superadmin/logout').catchError((_) => ApiResponse(null, null, 200));
      await _api.clearSession();
      throw ApiException('The super admin portal is available on the web only.', code: 'SUPER_ADMIN_WEB_ONLY');
    }
    await _store.setFlag(SecureStore.kSessionOnly, !remember);
    await _store.write(SecureStore.kLastEmail, email.trim().toLowerCase());
    state = SignedIn(await _loadMe());
  }

  Future<void> signOut() async {
    try {
      await _api.post('/api/auth/logout');
    } catch (e) {
      debugPrint('logout: $e');
    }
    await _api.clearSession();
    await _store.setFlag(SecureStore.kSessionOnly, false);
    state = const SignedOut();
  }
}

final sessionProvider = NotifierProvider<SessionController, SessionState>(SessionController.new);

/// The signed-in user. Only read this below the auth guard.
final meProvider = Provider<Me?>((ref) {
  final s = ref.watch(sessionProvider);
  return s is SignedIn ? s.me : null;
});
