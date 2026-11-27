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

void main() {
  testWidgets('logging out from a signed-in page goes to login without errors', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final backend = FakeBackend()
      ..on('GET /api/v1/auth/csrf', (_) => FakeResponse.ok({'csrfToken': 'c'}))
      ..on('GET /api/v1/auth/me', (_) => FakeResponse.ok({'user': userJson()}))
      ..on('GET /api/v1/notifications/unread-count', (_) => FakeResponse.ok({'unread': 0}))
      ..on('POST /api/v1/auth/logout', (_) => FakeResponse.ok({'loggedOut': true}));
    final dio = Dio(BaseOptions(baseUrl: 'http://api.test'))..httpClientAdapter = backend;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(ApiClient(dio, LocalRefreshLock())), sessionTransportProvider.overrideWithValue(FakeTransport())],
        retry: (_, _) => null,
        child: const RoadWatchApp(),
      ),
    );
    await tester.pumpAndSettle();
    final router = tester.element(find.byType(Navigator).first);
    expect(router, isNotNull);
    // Signed in as a citizen → home is /reports; open the profile and log out from the top bar.
    await tester.tap(find.byTooltip('Profile: Test Person'));
    await tester.pumpAndSettle();
    expect(find.text('Citizen profile'), findsOneWidget);
    await tester.tap(find.byTooltip('Log out'));
    await tester.pumpAndSettle();
    expect(find.text('Log in'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
