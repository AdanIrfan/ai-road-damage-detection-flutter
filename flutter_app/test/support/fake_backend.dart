import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:road_watch/core/api/api_client.dart';
import 'package:road_watch/core/api/refresh_lock.dart';

/// One recorded request.
class RecordedRequest {
  RecordedRequest(this.method, this.path, this.headers, this.body);

  final String method;
  final String path;
  final Map<String, dynamic> headers;
  final Object? body;
}

typedef Handler = FakeResponse Function(RecordedRequest request);

class FakeResponse {
  FakeResponse(this.status, this.json, {this.bytes});

  final int status;
  final Object? json;
  final List<int>? bytes;

  static FakeResponse ok(Object? data) => FakeResponse(200, {'success': true, 'data': data});

  static FakeResponse error(int status, String code, [String message = 'Error', Map<String, dynamic>? details]) => FakeResponse(status, {
    'success': false,
    'error': {'code': code, 'message': message, 'details': ?details},
  });
}

/// A Dio adapter that answers like the main backend, from per-route handlers. No network.
class FakeBackend implements HttpClientAdapter {
  final requests = <RecordedRequest>[];
  final _routes = <String, Handler>{};

  /// Key: "METHOD /path" (path without the query string).
  void on(String route, Handler handler) => _routes[route] = handler;

  int count(String route) => requests.where((r) => '${r.method} ${Uri.parse(r.path).path}' == route).length;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    Object? body = options.data;
    if (requestStream != null && body is! FormData) {
      final chunks = await requestStream.toList();
      final text = utf8.decode(chunks.expand((c) => c).toList());
      body = text.isEmpty ? null : jsonDecode(text);
    }
    final request = RecordedRequest(options.method, options.uri.toString().replaceFirst(RegExp(r'^https?://[^/]+'), ''), options.headers, body);
    requests.add(request);
    final key = '${options.method} ${options.uri.path}';
    final handler = _routes[key];
    final response = handler == null ? FakeResponse.error(404, 'NOT_FOUND') : handler(request);
    if (response.bytes != null) {
      return ResponseBody.fromBytes(
        response.bytes!,
        response.status,
        headers: {
          Headers.contentTypeHeader: ['image/jpeg'],
        },
      );
    }
    return ResponseBody.fromString(
      jsonEncode(response.json),
      response.status,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// An ApiClient wired to a [FakeBackend] with the CSRF endpoint already answering.
(ApiClient, FakeBackend) fakeApiClient() {
  final backend = FakeBackend()..on('GET /api/v1/auth/csrf', (_) => FakeResponse.ok({'csrfToken': 'csrf-1'}));
  final dio = Dio(BaseOptions(baseUrl: 'http://api.test'))..httpClientAdapter = backend;
  return (ApiClient(dio, LocalRefreshLock()), backend);
}

/// JSON builders that match the backend's response shapes.
Map<String, dynamic> userJson({String id = 'u1', String role = 'CITIZEN', bool mustChangePassword = false, String status = 'ACTIVE'}) => {
  'id': id,
  'fullName': 'Test Person',
  'mobileNumber': '+923001234567',
  'role': role,
  'status': status,
  'mobileVerifiedAt': '2026-11-01T10:00:00.000Z',
  'mustChangePassword': mustChangePassword,
  'createdAt': '2026-11-01T10:00:00.000Z',
  'updatedAt': '2026-11-01T10:00:00.000Z',
};
