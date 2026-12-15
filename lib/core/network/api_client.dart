import 'dart:async';
import 'dart:typed_data';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

import '../config/app_config.dart';
import '../utils/json.dart';
import 'api_exception.dart';

/// A successful backend reply: `{ success: true, data, message }`.
/// `held` is true for 202: an approval scheme stored the change for
/// maker-checker approval instead of applying it.
class ApiResponse {
  ApiResponse(this.data, this.message, this.status);
  final dynamic data;
  final String? message;
  final int status;
  bool get held => status == 202 || (data is Map && (data as Map)['pendingApproval'] == true);
  Json get json => asJson(data);
}

enum AuthLoss { sessionExpired, passwordChangeRequired }

/// The single gateway to the NEXORA backend (the mobile twin of the web's
/// `apiFetch`).
///
/// Authentication is the backend's own: httpOnly cookies. `erp_access_token`
/// (15 min) is sent on every request; `erp_refresh_token` (30 days, scoped to
/// `/api/auth`) is rotated by `POST /api/auth/refresh`. The cookie jar is
/// persisted in encrypted storage. On a 401 the client refreshes once
/// (single-flight, shared by concurrent requests) and replays the request;
/// if refreshing fails the session is over and [onAuthLost] fires.
class ApiClient {
  ApiClient({required String baseUrl, required this.cookieJar, this.onAuthLost}) {
    _dio = _build(baseUrl);
    _refreshDio = _build(baseUrl, withRefresh: false);
  }

  final CookieJar cookieJar;
  void Function(AuthLoss reason)? onAuthLost;

  late Dio _dio;
  late Dio _refreshDio;
  Future<bool>? _refreshing;

  String get baseUrl => _dio.options.baseUrl;

  void setBaseUrl(String url) {
    _dio.options.baseUrl = url;
    _refreshDio.options.baseUrl = url;
  }

  /// Tests only: route every request through a fake transport.
  @visibleForTesting
  void debugSetAdapter(HttpClientAdapter adapter) {
    _dio.httpClientAdapter = adapter;
    _refreshDio.httpClientAdapter = adapter;
  }

  Dio _build(String baseUrl, {bool withRefresh = true}) {
    final dio = Dio(BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: AppConfig.connectTimeout,
      receiveTimeout: AppConfig.receiveTimeout,
      headers: {'Accept': 'application/json', 'X-Client': 'nexora-android'},
      contentType: Headers.jsonContentType,
    ));
    dio.interceptors.add(CookieManager(cookieJar));
    if (withRefresh) {
      dio.interceptors.add(InterceptorsWrapper(onError: _onError));
    }
    return dio;
  }

  static bool _isAuthEndpoint(String path) {
    // `me` and `change-password` are ordinary protected routes; the rest of
    // /api/auth must never trigger a refresh loop.
    if (!path.startsWith('/api/auth/')) return false;
    return !(path == '/api/auth/me' || path == '/api/auth/change-password');
  }

  Future<void> _onError(DioException err, ErrorInterceptorHandler handler) async {
    final res = err.response;
    final opts = err.requestOptions;

    if (res?.statusCode == 403 && res?.data is Map && (res!.data as Map)['code'] == 'PASSWORD_CHANGE_REQUIRED') {
      onAuthLost?.call(AuthLoss.passwordChangeRequired);
      return handler.next(err);
    }

    if (res?.statusCode != 401 || _isAuthEndpoint(opts.path) || opts.extra['retried'] == true) {
      return handler.next(err);
    }

    final refreshed = await refreshSession();
    if (!refreshed) {
      onAuthLost?.call(AuthLoss.sessionExpired);
      return handler.next(err);
    }
    try {
      opts.extra['retried'] = true;
      // A multipart body can be read only once, so the replay needs a fresh copy.
      if (opts.data is FormData) opts.data = (opts.data as FormData).clone();
      final retry = await _dio.fetch<dynamic>(opts);
      return handler.resolve(retry);
    } on DioException catch (e) {
      return handler.next(e);
    }
  }

  /// Rotates the session. Concurrent callers share one network call.
  Future<bool> refreshSession() {
    return _refreshing ??= () async {
      try {
        await _refreshDio.post<dynamic>('/api/auth/refresh');
        return true;
      } catch (_) {
        return false;
      } finally {
        // Let the next expiry trigger a fresh refresh.
        scheduleMicrotask(() => _refreshing = null);
      }
    }();
  }

  Future<ApiResponse> get(String path, {Map<String, dynamic>? query}) => _send('GET', path, query: query);
  Future<ApiResponse> post(String path, {Object? body, Map<String, dynamic>? query}) => _send('POST', path, body: body ?? const <String, dynamic>{}, query: query);
  Future<ApiResponse> patch(String path, {Object? body}) => _send('PATCH', path, body: body);
  Future<ApiResponse> put(String path, {Object? body}) => _send('PUT', path, body: body);
  Future<ApiResponse> delete(String path, {Object? body, Map<String, dynamic>? query}) => _send('DELETE', path, body: body, query: query);

  /// Multipart upload of one file under the field name "file" (photos, bills).
  Future<ApiResponse> upload(String path, {required List<int> bytes, required String filename}) async {
    final ext = filename.split('.').last.toLowerCase();
    final type = switch (ext) { 'png' => DioMediaType('image', 'png'), 'webp' => DioMediaType('image', 'webp'), 'pdf' => DioMediaType('application', 'pdf'), _ => DioMediaType('image', 'jpeg') };
    return _send('POST', path, body: FormData.fromMap({'file': MultipartFile.fromBytes(bytes, filename: filename, contentType: type)}));
  }

  /// GET returning `data` as a JSON object.
  Future<Json> getJson(String path, {Map<String, dynamic>? query}) async => (await get(path, query: query)).json;

  /// Binary download (salary slip PDFs). Errors still arrive as JSON.
  Future<Uint8List> getBytes(String path) async {
    try {
      final res = await _dio.get<List<int>>(path, options: Options(responseType: ResponseType.bytes, headers: {'Accept': 'application/pdf, application/json'}));
      return Uint8List.fromList(res.data ?? const []);
    } on DioException catch (e) {
      final data = e.response?.data;
      if (data is List<int>) {
        // The error body came back as bytes; decode it so the message survives.
        try {
          final text = String.fromCharCodes(data);
          final code = RegExp(r'"code"\s*:\s*"([^"]+)"').firstMatch(text)?.group(1);
          final msg = RegExp(r'"message"\s*:\s*"([^"]+)"').firstMatch(text)?.group(1);
          throw ApiException(msg ?? 'Download failed', code: code ?? 'DOWNLOAD_FAILED', status: e.response?.statusCode);
        } on FormatException {
          // fall through
        }
      }
      throw ApiException.fromDio(e);
    }
  }

  Future<ApiResponse> _send(String method, String path, {Object? body, Map<String, dynamic>? query}) async {
    try {
      final res = await _dio.request<dynamic>(
        path,
        data: body,
        queryParameters: _cleanQuery(query),
        options: Options(method: method, contentType: body is FormData ? Headers.multipartFormDataContentType : null),
      );
      final data = res.data;
      if (data is Map) {
        final j = data.cast<String, dynamic>();
        if (j['success'] == false) {
          throw ApiException(j.str('message', 'Request failed'), code: j.str('code', 'FAILED'), status: res.statusCode);
        }
        return ApiResponse(j['data'], j.strOrNull('message'), res.statusCode ?? 200);
      }
      return ApiResponse(data, null, res.statusCode ?? 200);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  /// Drops null/empty values so optional filters are simply not sent.
  static Map<String, dynamic>? _cleanQuery(Map<String, dynamic>? q) {
    if (q == null) return null;
    final out = <String, dynamic>{};
    q.forEach((k, v) {
      if (v == null) return;
      if (v is String && v.trim().isEmpty) return;
      out[k] = v is bool ? v.toString() : v;
    });
    return out;
  }

  Future<void> clearSession() => cookieJar.deleteAll();
}
