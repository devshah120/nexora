import 'dart:convert';
import 'dart:typed_data';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/core/network/api_client.dart';
import 'package:nexora/core/network/api_exception.dart';

/// Scripted backend: answers by path, records every call.
class FakeBackend implements HttpClientAdapter {
  final calls = <String>[];
  bool sessionValid = false;
  bool refreshWorks = true;
  int refreshCalls = 0;

  ResponseBody _json(int status, Object body, {Map<String, List<String>> headers = const {}}) => ResponseBody.fromString(
        jsonEncode(body),
        status,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
          ...headers,
        },
      );

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    calls.add('${options.method} ${options.path}');
    switch (options.path) {
      case '/api/auth/refresh':
        refreshCalls++;
        await Future<void>.delayed(const Duration(milliseconds: 20));
        if (!refreshWorks) return _json(401, {'success': false, 'message': 'Invalid or expired session', 'code': 'SESSION_EXPIRED'});
        sessionValid = true;
        return _json(200, {'success': true, 'data': null});
      case '/api/protected':
        if (!sessionValid) return _json(401, {'success': false, 'message': 'Session expired, please log in again', 'code': 'SESSION_EXPIRED'});
        return _json(200, {'success': true, 'data': {'ok': true}, 'message': 'fine'});
      case '/api/held':
        return _json(202, {'success': true, 'data': {'pendingApproval': true, 'requestNo': 'APR-1'}, 'message': 'Sent for approval'});
      case '/api/forced-change':
        return _json(403, {'success': false, 'message': 'Change your temporary password to continue.', 'code': 'PASSWORD_CHANGE_REQUIRED'});
      case '/api/validate':
        return _json(400, {
          'success': false,
          'message': 'Validation failed',
          'code': 'VALIDATION_ERROR',
          'errors': [
            {'path': ['lines', 0, 'quantity'], 'message': 'Number must be greater than 0'},
          ],
        });
    }
    return _json(404, {'success': false, 'message': 'Not found', 'code': 'NOT_FOUND'});
  }

  @override
  void close({bool force = false}) {}
}

ApiClient clientWith(FakeBackend backend, {void Function(AuthLoss)? onLost}) {
  final api = ApiClient(baseUrl: 'https://erp.test', cookieJar: CookieJar(), onAuthLost: onLost);
  api.debugSetAdapter(backend);
  return api;
}

void main() {
  test('unwraps the { success, data, message } envelope', () async {
    final b = FakeBackend()..sessionValid = true;
    final res = await clientWith(b).get('/api/protected');
    expect(res.json['ok'], isTrue);
    expect(res.message, 'fine');
    expect(res.held, isFalse);
  });

  test('a 401 refreshes once and replays the request', () async {
    final b = FakeBackend();
    final res = await clientWith(b).get('/api/protected');
    expect(res.json['ok'], isTrue);
    expect(b.refreshCalls, 1);
    expect(b.calls, ['GET /api/protected', 'POST /api/auth/refresh', 'GET /api/protected']);
  });

  test('concurrent 401s share a single refresh (single-flight)', () async {
    final b = FakeBackend();
    final api = clientWith(b);
    final results = await Future.wait([api.get('/api/protected'), api.get('/api/protected'), api.get('/api/protected')]);
    expect(results.every((r) => r.json['ok'] == true), isTrue);
    expect(b.refreshCalls, 1);
  });

  test('a failed refresh ends the session and surfaces 401', () async {
    final b = FakeBackend()..refreshWorks = false;
    AuthLoss? lost;
    final api = clientWith(b, onLost: (r) => lost = r);
    await expectLater(api.get('/api/protected'), throwsA(isA<ApiException>().having((e) => e.status, 'status', 401)));
    expect(lost, AuthLoss.sessionExpired);
  });

  test('202 is reported as held for approval', () async {
    final res = await clientWith(FakeBackend()).post('/api/held');
    expect(res.held, isTrue);
    expect(res.message, 'Sent for approval');
  });

  test('PASSWORD_CHANGE_REQUIRED is reported to the session', () async {
    AuthLoss? lost;
    final api = clientWith(FakeBackend(), onLost: (r) => lost = r);
    await expectLater(api.get('/api/forced-change'), throwsA(isA<ApiException>().having((e) => e.isPasswordChangeRequired, 'forced', isTrue)));
    expect(lost, AuthLoss.passwordChangeRequired);
  });

  test('validation issues become field errors', () async {
    try {
      await clientWith(FakeBackend()).post('/api/validate');
      fail('should throw');
    } on ApiException catch (e) {
      expect(e.code, 'VALIDATION_ERROR');
      expect(e.fieldErrors['lines.0.quantity'], 'Number must be greater than 0');
      expect(e.displayMessage, 'Number must be greater than 0');
    }
  });

  test('auth endpoints never trigger a refresh loop', () async {
    final b = FakeBackend()..refreshWorks = false;
    final api = clientWith(b);
    expect(await api.refreshSession(), isFalse);
    expect(b.refreshCalls, 1);
  });
}
