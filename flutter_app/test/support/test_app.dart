import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:road_watch/core/api/api_client.dart';
import 'package:road_watch/core/api/refresh_lock.dart';
import 'package:road_watch/core/api/session_transport.dart';
import 'package:road_watch/core/auth/auth_controller.dart';
import 'package:road_watch/core/providers.dart';
import 'package:road_watch/core/theme/app_theme.dart';
import 'package:road_watch/data/models/user.dart';
import 'package:road_watch/shared/widgets/toast.dart';
import 'package:dio/dio.dart';

import 'fake_backend.dart';

/// Session transport for widget tests (no cookies, no platform channels).
class FakeTransport implements SessionTransport {
  @override
  Future<void> configure(Dio dio) async {}

  @override
  Future<void> clear() async {}

  @override
  Future<String?> cookieHeaderFor(Uri uri) async => null;

  @override
  RefreshLock get refreshLock => LocalRefreshLock();

  @override
  bool get isBrowser => true;
}

/// Auth state fixed to one user, so screens render without a /auth/me round trip.
class FixedAuth extends AuthController {
  FixedAuth(this.initial);
  final AuthState initial;

  @override
  AuthState build() => initial;
}

/// Pumps [child] inside the Civic Ink theme, a router (so context.go works) and providers wired
/// to [backend]. Returns the list of locations the screen navigated to.
/// [fullPage]: the widget is a whole page with its own Scaffold (login, landing); otherwise it is
/// shell content and is placed in a scrolling Scaffold like the app shell does.
Future<List<String>> pumpScreen(
  WidgetTester tester,
  Widget child, {
  required FakeBackend backend,
  User? user,
  Size size = const Size(1280, 900),
  bool fullPage = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final dio = Dio(BaseOptions(baseUrl: 'http://api.test'))..httpClientAdapter = backend;
  final api = ApiClient(dio, LocalRefreshLock());
  final navigations = <String>[];
  final router = GoRouter(
    initialLocation: '/screen',
    routes: [
      GoRoute(
        path: '/screen',
        builder: (context, state) => fullPage
            ? child
            : Scaffold(
                body: SingleChildScrollView(padding: const EdgeInsets.all(16), child: child),
              ),
      ),
      GoRoute(
        path: '/:rest(.*)',
        builder: (context, state) {
          navigations.add(state.uri.toString());
          return Scaffold(body: Text('navigated:${state.uri}'));
        },
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(api),
        sessionTransportProvider.overrideWithValue(FakeTransport()),
        authControllerProvider.overrideWith(() => FixedAuth(user == null ? const Anonymous() : Authenticated(user))),
      ],
      retry: (_, _) => null,
      child: MaterialApp.router(theme: buildTheme(Brightness.light), routerConfig: router, scaffoldMessengerKey: Toast.messengerKey),
    ),
  );
  return navigations;
}
