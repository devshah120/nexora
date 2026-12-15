import 'package:dio/dio.dart';

import '../utils/json.dart';

/// Every failure the app shows comes through here, carrying the backend's
/// stable error `code` (INVALID_CREDENTIALS, APPROVAL_NOT_YOURS, ...) so
/// screens react to codes, not to message text.
class ApiException implements Exception {
  ApiException(this.message, {this.code = 'UNKNOWN', this.status, this.fieldErrors = const {}});

  final String message;
  final String code;
  final int? status;

  /// Zod validation issues keyed by field path ("lines.0.quantity").
  final Map<String, String> fieldErrors;

  bool get isNetwork => code == 'NETWORK' || code == 'TIMEOUT';
  bool get isUnauthorized => status == 401;
  bool get isForbidden => status == 403;
  bool get isNotFound => status == 404;
  bool get isPasswordChangeRequired => code == 'PASSWORD_CHANGE_REQUIRED';
  bool get isProductNotEnabled => code == 'PRODUCT_NOT_ENABLED';

  /// The best single sentence to show a person.
  String get displayMessage {
    if (code == 'VALIDATION_ERROR' && fieldErrors.isNotEmpty) return fieldErrors.values.first;
    return message;
  }

  factory ApiException.fromDio(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return ApiException('The server is taking too long to respond. Check your connection and try again.', code: 'TIMEOUT');
      case DioExceptionType.connectionError:
        return ApiException("Can't reach the NEXORA server. Check your internet connection.", code: 'NETWORK');
      case DioExceptionType.badCertificate:
        return ApiException("The server's security certificate isn't trusted.", code: 'BAD_CERTIFICATE');
      case DioExceptionType.cancel:
        return ApiException('Request cancelled', code: 'CANCELLED');
      case DioExceptionType.badResponse:
      case DioExceptionType.unknown:
        break;
    }
    final res = e.response;
    if (res == null) {
      return ApiException("Can't reach the NEXORA server. Check your internet connection.", code: 'NETWORK');
    }
    final body = res.data;
    if (body is Map) {
      final j = body.cast<String, dynamic>();
      return ApiException(
        j.str('message', _fallbackFor(res.statusCode)),
        code: j.str('code', 'HTTP_${res.statusCode}'),
        status: res.statusCode,
        fieldErrors: _issues(j['errors']),
      );
    }
    return ApiException(_fallbackFor(res.statusCode), code: 'HTTP_${res.statusCode}', status: res.statusCode);
  }

  static String _fallbackFor(int? status) => switch (status) {
        401 => 'Your session has ended. Sign in again.',
        403 => "You don't have access to this.",
        404 => 'Not found.',
        409 => 'This changed while you were working. Refresh and try again.',
        429 => 'Too many attempts. Wait a minute and try again.',
        _ => 'Something went wrong on the server. Try again.',
      };

  static Map<String, String> _issues(dynamic errors) {
    if (errors is! List) return const {};
    final out = <String, String>{};
    for (final raw in errors) {
      if (raw is! Map) continue;
      final issue = raw.cast<String, dynamic>();
      final path = issue['path'];
      final key = path is List ? path.join('.') : '';
      out.putIfAbsent(key, () => issue.str('message', 'Invalid value'));
    }
    return out;
  }

  @override
  String toString() => 'ApiException($code, $status): $message';
}
