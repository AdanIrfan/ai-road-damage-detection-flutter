import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'api_error.dart';
import 'refresh_lock.dart';

/// Turns the `data` part of a success response into a typed value.
typedef Decoder<T> = T Function(dynamic data);

/// The ONLY HTTP client for the main backend (port of the React `lib/api.ts`).
///
/// - The session lives in httpOnly cookies set by the backend. On the web the browser keeps them
///   (requests are sent "with credentials"); on Android/iOS a cookie jar kept in the
///   Keychain/Keystore does (see `session_transport_io.dart`). Tokens are never readable by app code.
/// - State-changing requests send the CSRF token (kept in memory only) in `X-CSRF-Token`.
/// - On a 401 the client tries ONE silent session refresh and retries the request once.
///   Refreshes are single-flight, and on the web also serialised across tabs (refresh tokens are
///   single-use; the server treats a reused one as theft and ends the whole session).
class ApiClient {
  ApiClient(this._dio, this._lock) {
    final options = _dio.options;
    // Every status is handled here (error bodies carry the backend's code and message).
    options.validateStatus = (_) => true;
    options.connectTimeout = const Duration(seconds: 15);
    // Report submission waits for the AI analysis (backend timeout 30 s by default).
    options.receiveTimeout = const Duration(seconds: 90);
  }

  final Dio _dio;
  final RefreshLock _lock;

  String? _csrfToken;
  Future<String>? _csrfRequest;
  Future<bool>? _refreshRequest;
  final _sessionEnded = StreamController<void>.broadcast();

  static const _safeMethods = {'GET', 'HEAD', 'OPTIONS'};

  /// Auth endpoints that must never trigger an automatic refresh.
  static const _noRefreshPaths = [
    '/api/v1/auth/login',
    '/api/v1/auth/refresh',
    '/api/v1/auth/logout',
    '/api/v1/auth/register',
    '/api/v1/auth/otp',
  ];

  /// Fires when the session ended unexpectedly (refresh failed), so the UI can log out.
  Stream<void> get sessionEnded => _sessionEnded.stream;

  Future<T> get<T>(String path, Decoder<T> decode) => _request('GET', path, decode);

  Future<T> post<T>(String path, Decoder<T> decode, [Object? body]) => _request('POST', path, decode, body: body);

  Future<T> patch<T>(String path, Decoder<T> decode, [Object? body]) => _request('PATCH', path, decode, body: body);

  /// multipart/form-data upload. A builder is needed because a FormData can be sent only once
  /// and the request may be retried after a session refresh.
  Future<T> postForm<T>(String path, Decoder<T> decode, FormData Function() form) =>
      _request('POST', path, decode, form: form);

  /// Downloads a protected binary resource (a report or repair photo) with the session.
  Future<Uint8List> getBytes(String path, {int attempt = 0}) async {
    final response = await _send('GET', path, accept: 'image/*', bytes: true);
    final status = response.statusCode ?? 0;
    if (status >= 200 && status < 300 && response.data is List<int>) {
      return Uint8List.fromList(response.data as List<int>);
    }
    if (status == 401 && attempt == 0) {
      if (await refreshSession()) return getBytes(path, attempt: 1);
      _sessionEnded.add(null);
    }
    throw _errorFromBytes(response);
  }

  /// Ends any cached CSRF token, e.g. after logout.
  void forgetCsrfToken() => _csrfToken = null;

  Future<T> _request<T>(
    String method,
    String path,
    Decoder<T> decode, {
    Object? body,
    FormData Function()? form,
    int attempt = 0,
  }) async {
    final unsafe = !_safeMethods.contains(method);
    final response = await _send(
      method,
      path,
      body: unsafe ? (form != null ? form() : (body ?? const <String, dynamic>{})) : null,
      csrf: unsafe ? await _getCsrfToken() : null,
    );
    try {
      return decode(_parse(response));
    } on ApiError catch (error) {
      if (attempt > 0) rethrow;
      if (error.code == 'CSRF_TOKEN_INVALID') {
        _csrfToken = null;
        return _request(method, path, decode, body: body, form: form, attempt: attempt + 1);
      }
      final canRefresh = !_noRefreshPaths.any(path.startsWith);
      if (error.status == 401 && canRefresh && (error.code == 'TOKEN_EXPIRED' || error.code == 'UNAUTHENTICATED')) {
        if (await refreshSession()) {
          return _request(method, path, decode, body: body, form: form, attempt: attempt + 1);
        }
        _sessionEnded.add(null);
      }
      rethrow;
    }
  }

  Future<Response<dynamic>> _send(
    String method,
    String path, {
    Object? body,
    String? csrf,
    String accept = 'application/json',
    bool bytes = false,
  }) async {
    final headers = <String, dynamic>{'Accept': accept};
    if (csrf != null) headers['X-CSRF-Token'] = csrf;
    if (body != null && body is! FormData) headers['Content-Type'] = 'application/json';
    try {
      return await _dio.request<dynamic>(
        path,
        data: body,
        options: Options(
          method: method,
          headers: headers,
          responseType: bytes ? ResponseType.bytes : ResponseType.json,
        ),
      );
    } on DioException catch (_) {
      throw ApiError(0, ApiError.networkCode, 'Cannot reach the server. Check your connection and try again.');
    }
  }

  dynamic _parse(Response<dynamic> response) {
    final status = response.statusCode ?? 0;
    final json = response.data;
    if (json is Map && status >= 200 && status < 300 && json['success'] == true) {
      return json['data'];
    }
    if (json is Map && json['error'] is Map) {
      final error = json['error'] as Map;
      final details = error['details'];
      throw ApiError(
        status,
        '${error['code'] ?? 'UNKNOWN_ERROR'}',
        '${error['message'] ?? 'Something went wrong. Please try again.'}',
        details is Map ? Map<String, dynamic>.from(details) : null,
      );
    }
    throw ApiError(status, 'INVALID_RESPONSE', 'The server returned an unexpected response.');
  }

  ApiError _errorFromBytes(Response<dynamic> response) {
    // Error responses to image requests are still JSON; decode them for the message.
    try {
      final data = response.data;
      if (data is List<int>) {
        final json = jsonDecode(utf8.decode(data));
        _parse(Response<dynamic>(requestOptions: response.requestOptions, statusCode: response.statusCode, data: json));
      }
    } on ApiError catch (error) {
      return error;
    } catch (_) {
      // Not JSON: fall through to the generic message.
    }
    return ApiError(response.statusCode ?? 0, 'UNKNOWN_ERROR', 'The image could not be loaded.');
  }

  Future<String> _getCsrfToken() {
    final cached = _csrfToken;
    if (cached != null) return Future.value(cached);
    return _csrfRequest ??= () async {
      try {
        final data = _parse(await _send('GET', '/api/v1/auth/csrf'));
        final token = '${(data as Map)['csrfToken']}';
        _csrfToken = token;
        return token;
      } finally {
        _csrfRequest = null;
      }
    }();
  }

  /// Refreshes the session once; concurrent callers share the same attempt.
  Future<bool> refreshSession() {
    return _refreshRequest ??= () async {
      try {
        return await _lock.run((waitedForAnother) async {
          try {
            if (waitedForAnother && await _sessionIsValid()) return true;
            _parse(await _send('POST', '/api/v1/auth/refresh', body: const <String, dynamic>{}, csrf: await _getCsrfToken()));
            return true;
          } catch (_) {
            return false;
          }
        });
      } finally {
        _refreshRequest = null;
      }
    }();
  }

  /// True if the current cookies already carry a valid session (e.g. renewed by another tab).
  Future<bool> _sessionIsValid() async {
    try {
      final response = await _send('GET', '/api/v1/auth/me');
      final status = response.statusCode ?? 0;
      return status >= 200 && status < 300;
    } catch (_) {
      return false;
    }
  }

  void dispose() {
    _sessionEnded.close();
    _dio.close();
  }
}
