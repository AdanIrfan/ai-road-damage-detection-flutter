import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:road_watch/core/api/api_error.dart';

import '../support/fake_backend.dart';

void main() {
  group('ApiClient', () {
    test('GET returns the data of a success envelope and sends no CSRF token', () async {
      final (api, backend) = fakeApiClient();
      backend.on('GET /api/v1/things', (_) => FakeResponse.ok({'value': 42}));

      final value = await api.get('/api/v1/things', (d) => (d as Map)['value']);

      expect(value, 42);
      expect(backend.count('GET /api/v1/auth/csrf'), 0);
      expect(backend.requests.single.headers.containsKey('X-CSRF-Token'), isFalse);
    });

    test('state-changing requests fetch the CSRF token once and send it in X-CSRF-Token', () async {
      final (api, backend) = fakeApiClient();
      backend.on('POST /api/v1/things', (_) => FakeResponse.ok({}));

      await api.post('/api/v1/things', (_) {}, {'a': 1});
      await api.post('/api/v1/things', (_) {}, {'a': 2});

      expect(backend.count('GET /api/v1/auth/csrf'), 1);
      final posts = backend.requests.where((r) => r.method == 'POST').toList();
      expect(posts.map((r) => r.headers['X-CSRF-Token']), everyElement('csrf-1'));
      expect(posts.first.body, {'a': 1});
    });

    test('an empty POST still sends a JSON object body (the backend validates bodies)', () async {
      final (api, backend) = fakeApiClient();
      backend.on('POST /api/v1/things', (_) => FakeResponse.ok({}));
      await api.post('/api/v1/things', (_) {});
      expect(backend.requests.last.body, <String, dynamic>{});
    });

    test('error envelopes become ApiError with code, message and field errors', () async {
      final (api, backend) = fakeApiClient();
      backend.on(
        'POST /api/v1/auth/register',
        (_) => FakeResponse.error(400, 'VALIDATION_ERROR', 'Check the form.', {
          'fields': {
            'mobileNumber': ['Enter a valid mobile number.'],
          },
        }),
      );

      final error = await api.post('/api/v1/auth/register', (_) {}, {}).then<ApiError?>((_) => null, onError: (Object e) => e as ApiError);

      expect(error!.status, 400);
      expect(error.code, 'VALIDATION_ERROR');
      expect(error.message, 'Check the form.');
      expect(error.fieldError('mobileNumber'), 'Enter a valid mobile number.');
    });

    test('an expired access token is refreshed once and the request retried', () async {
      final (api, backend) = fakeApiClient();
      var expired = true;
      backend.on('GET /api/v1/reports', (_) => expired ? FakeResponse.error(401, 'TOKEN_EXPIRED') : FakeResponse.ok({'ok': true}));
      backend.on('POST /api/v1/auth/refresh', (_) {
        expired = false;
        return FakeResponse.ok({'user': userJson()});
      });

      final result = await api.get('/api/v1/reports', (d) => (d as Map)['ok']);

      expect(result, isTrue);
      expect(backend.count('POST /api/v1/auth/refresh'), 1);
      expect(backend.count('GET /api/v1/reports'), 2);
    });

    test('concurrent 401s share ONE refresh (refresh tokens are single-use)', () async {
      final (api, backend) = fakeApiClient();
      var expired = true;
      backend.on('GET /api/v1/a', (_) => expired ? FakeResponse.error(401, 'TOKEN_EXPIRED') : FakeResponse.ok(1));
      backend.on('GET /api/v1/b', (_) => expired ? FakeResponse.error(401, 'TOKEN_EXPIRED') : FakeResponse.ok(2));
      backend.on('POST /api/v1/auth/refresh', (_) {
        expired = false;
        return FakeResponse.ok({'user': userJson()});
      });

      final results = await Future.wait([api.get('/api/v1/a', (d) => d), api.get('/api/v1/b', (d) => d)]);

      expect(results, [1, 2]);
      expect(backend.count('POST /api/v1/auth/refresh'), 1);
    });

    test('a failed refresh signals the end of the session and rethrows the 401', () async {
      final (api, backend) = fakeApiClient();
      backend.on('GET /api/v1/reports', (_) => FakeResponse.error(401, 'TOKEN_EXPIRED'));
      backend.on('POST /api/v1/auth/refresh', (_) => FakeResponse.error(401, 'SESSION_INVALID'));
      final ended = Completer<void>();
      api.sessionEnded.listen((_) => ended.complete());

      await expectLater(api.get('/api/v1/reports', (d) => d), throwsA(isA<ApiError>().having((e) => e.status, 'status', 401)));
      await ended.future.timeout(const Duration(seconds: 1));
    });

    test('auth endpoints never trigger an automatic refresh', () async {
      final (api, backend) = fakeApiClient();
      backend.on('POST /api/v1/auth/login', (_) => FakeResponse.error(401, 'INVALID_CREDENTIALS'));

      await expectLater(api.post('/api/v1/auth/login', (d) => d, {}), throwsA(isA<ApiError>()));
      expect(backend.count('POST /api/v1/auth/refresh'), 0);
    });

    test('a rejected CSRF token is fetched again and the request retried once', () async {
      final (api, backend) = fakeApiClient();
      var calls = 0;
      backend.on('POST /api/v1/things', (_) => ++calls == 1 ? FakeResponse.error(403, 'CSRF_TOKEN_INVALID') : FakeResponse.ok('done'));

      final result = await api.post('/api/v1/things', (d) => d);

      expect(result, 'done');
      expect(backend.count('GET /api/v1/auth/csrf'), 2);
    });

    test('an unexpected response body becomes INVALID_RESPONSE', () async {
      final (api, backend) = fakeApiClient();
      backend.on('GET /api/v1/odd', (_) => FakeResponse(200, ['not', 'an', 'envelope']));
      await expectLater(api.get('/api/v1/odd', (d) => d), throwsA(isA<ApiError>().having((e) => e.code, 'code', 'INVALID_RESPONSE')));
    });

    test('protected image bytes are downloaded with the session and errors keep the server message', () async {
      final (api, backend) = fakeApiClient();
      backend.on('GET /api/v1/reports/r1/images/i1', (_) => FakeResponse(200, null, bytes: [0xFF, 0xD8, 0xFF, 0x00]));
      backend.on('GET /api/v1/reports/r1/images/i2', (_) => FakeResponse.error(404, 'IMAGE_NOT_FOUND', 'Image not found.'));

      expect(await api.getBytes('/api/v1/reports/r1/images/i1'), [0xFF, 0xD8, 0xFF, 0x00]);
      await expectLater(
        api.getBytes('/api/v1/reports/r1/images/i2'),
        throwsA(isA<ApiError>().having((e) => e.code, 'code', 'IMAGE_NOT_FOUND').having((e) => e.message, 'message', 'Image not found.')),
      );
    });
  });
}
