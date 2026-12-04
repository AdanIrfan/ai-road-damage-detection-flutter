import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:road_watch/app.dart';
import 'package:road_watch/core/api/api_client.dart';
import 'package:road_watch/core/api/refresh_lock.dart';
import 'package:road_watch/core/providers.dart';

import '../support/fake_backend.dart';
import '../support/test_app.dart';

/// Regression test (audit 2026-12-04): when the server cannot be reached while the app starts, the
/// app must not show the login form (the user's session may still be valid) — it explains the
/// problem and offers "Try again", which restores the signed-in page once the server is back.
void main() {
  Future<FakeBackend> start(WidgetTester tester, {required bool Function() online}) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final backend = FakeBackend()
      ..on('GET /api/v1/auth/csrf', (_) => FakeResponse.ok({'csrfToken': 'c'}))
      ..on('GET /api/v1/auth/me', (_) => online() ? FakeResponse.ok({'user': userJson()}) : throw StateError('offline'))
      ..on('GET /api/v1/notifications/unread-count', (_) => FakeResponse.ok({'unread': 0}))
      ..on('GET /api/v1/reports', (_) => FakeResponse.ok({'items': [], 'page': 1, 'pageSize': 10, 'total': 0}))
      ..on(
        'GET /api/v1/reports/summary',
        (_) => FakeResponse.ok({
          'summary': {'total': 0, 'byStatus': <String, int>{}},
        }),
      );
    final dio = Dio(BaseOptions(baseUrl: 'http://api.test'))..httpClientAdapter = backend;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(ApiClient(dio, LocalRefreshLock())), sessionTransportProvider.overrideWithValue(FakeTransport())],
        retry: (_, _) => null,
        child: const RoadWatchApp(),
      ),
    );
    await tester.pumpAndSettle();
    return backend;
  }

  testWidgets('offline at start-up: a retry page instead of the login form, then signed in after "Try again"', (tester) async {
    var online = false;
    final backend = await start(tester, online: () => online);

    expect(find.text('Cannot reach the server'), findsOneWidget);
    expect(find.text('Log in'), findsNothing, reason: 'a possibly signed-in user must not be sent to the login form');
    expect(backend.count('POST /api/v1/auth/refresh'), 0, reason: 'a network error is not a reason to refresh (or end) the session');

    online = true;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Cannot reach the server'), findsNothing);
    expect(find.text('Your reports'), findsOneWidget, reason: 'the signed-in citizen lands on their reports');
  });

  testWidgets('a visitor who is really logged out (401) still gets the normal public pages', (tester) async {
    final backend = FakeBackend()
      ..on('GET /api/v1/auth/csrf', (_) => FakeResponse.ok({'csrfToken': 'c'}))
      ..on('GET /api/v1/auth/me', (_) => FakeResponse.error(401, 'UNAUTHENTICATED'))
      ..on('POST /api/v1/auth/refresh', (_) => FakeResponse.error(401, 'SESSION_INVALID'));
    final dio = Dio(BaseOptions(baseUrl: 'http://api.test'))..httpClientAdapter = backend;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(ApiClient(dio, LocalRefreshLock())), sessionTransportProvider.overrideWithValue(FakeTransport())],
        retry: (_, _) => null,
        child: const RoadWatchApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Cannot reach the server'), findsNothing);
  });
}
