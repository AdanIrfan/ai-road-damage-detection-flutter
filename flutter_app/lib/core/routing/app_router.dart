import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/user.dart';
import '../../features/admin/admin_analytics_screen.dart';
import '../../features/admin/admin_dashboard_screen.dart';
import '../../features/admin/admin_map_screen.dart';
import '../../features/admin/admin_report_detail_screen.dart';
import '../../features/admin/admin_reports_screen.dart';
import '../../features/admin/engineer_detail_screen.dart';
import '../../features/admin/engineers_screen.dart';
import '../../features/auth/change_password_screen.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/register_screen.dart';
import '../../features/auth/verify_otp_screen.dart';
import '../../features/chat/chat_screen.dart';
import '../../features/citizen/citizen_dashboard_screen.dart';
import '../../features/citizen/new_report_screen.dart';
import '../../features/citizen/report_detail_screen.dart';
import '../../features/engineer/engineer_dashboard_screen.dart';
import '../../features/engineer/engineer_history_screen.dart';
import '../../features/engineer/engineer_job_detail_screen.dart';
import '../../features/notifications/notifications_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/public/landing_screen.dart';
import '../../features/public/not_found_screen.dart';
import '../../shared/layout/app_shell.dart';
import '../../shared/widgets/ui.dart';
import '../auth/auth_controller.dart';

/// Lets go_router re-run its redirects whenever the auth state changes.
class _AuthRefresh extends ChangeNotifier {
  _AuthRefresh(Ref ref) {
    ref.listen(authControllerProvider, (_, _) => notifyListeners());
  }
}

const _publicOnly = {'/login', '/register', '/verify'};

/// Which roles may open a path. Hiding pages is for user experience only: the backend
/// independently rejects requests from the wrong role (CLAUDE.md §5).
Set<UserRole>? rolesFor(String path) {
  if (path == '/reports' || path.startsWith('/reports/')) return {UserRole.CITIZEN};
  if (path == '/admin' || path.startsWith('/admin/')) return {UserRole.ADMIN};
  if (path == '/engineer' || path.startsWith('/engineer/')) return {UserRole.ENGINEER};
  if (path == '/chat') return {UserRole.ADMIN, UserRole.ENGINEER};
  return null;
}

/// A "return to" target from the query string, accepted only if it is an in-app path (never an
/// open redirect to another site).
String? safeReturnPath(String? from) {
  if (from == null || !from.startsWith('/') || from.startsWith('//') || from.contains('\\')) return null;
  return from;
}

/// The routing rules of the React guards (RequireAuth, RequireRole, PublicOnly, HomeRedirect), as
/// one pure function so they can be unit-tested.
String? authRedirect(AuthState auth, Uri uri) {
  final path = uri.path;
  // Screens show a spinner until the session is known, or a retry page if the server could not be
  // reached; in both cases nothing is known about the user, so nobody is sent to /login.
  if (auth is AuthLoading || auth is ServerUnreachable) return null;
  if (auth is Anonymous) {
    if (path == '/' || _publicOnly.contains(path)) return null;
    if (rolesFor(path) == null && !const {'/profile', '/notifications', '/change-password'}.contains(path)) return null; // 404 page
    return Uri(path: '/login', queryParameters: {'from': uri.toString()}).toString();
  }
  final user = (auth as Authenticated).user;
  if (user.mustChangePassword && path != '/change-password') return '/change-password';
  if (path == '/' || _publicOnly.contains(path)) return homePathFor(user);
  if (path == '/change-password' && !user.mustChangePassword) return null; // still allowed (no-op form)
  final roles = rolesFor(path);
  if (roles != null && !roles.contains(user.role)) return homePathFor(user);
  return null;
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refresh = _AuthRefresh(ref);
  ref.onDispose(refresh.dispose);

  Widget unreachable(WidgetRef ref) => ServerUnreachablePage(onRetry: () => ref.read(authControllerProvider.notifier).retrySessionCheck());

  Widget gate(Widget child) => Consumer(
    builder: (context, ref, _) => switch (ref.watch(authControllerProvider)) {
      AuthLoading() => const FullPageSpinner(),
      ServerUnreachable() => unreachable(ref),
      _ => child,
    },
  );

  // Pages that need a user: while the state is not Authenticated (session check, or the moment
  // between logout and the redirect to /login) show a spinner instead of building without a user.
  Widget signedIn(Widget child) => Consumer(
    builder: (context, ref, _) => switch (ref.watch(authControllerProvider)) {
      Authenticated() => child,
      ServerUnreachable() => unreachable(ref),
      _ => const FullPageSpinner(),
    },
  );

  return GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) => authRedirect(ref.read(authControllerProvider), state.uri),
    errorBuilder: (context, state) => const NotFoundScreen(),
    routes: [
      GoRoute(path: '/', builder: (context, state) => gate(const LandingScreen())),
      GoRoute(
        path: '/login',
        builder: (context, state) => gate(LoginScreen(from: safeReturnPath(state.uri.queryParameters['from']), notice: state.extra as String?)),
      ),
      GoRoute(path: '/register', builder: (context, state) => gate(const RegisterScreen())),
      GoRoute(
        path: '/verify',
        builder: (context, state) => gate(VerifyOtpScreen(mobile: state.uri.queryParameters['mobile'] ?? '', args: state.extra as VerifyArgs?)),
      ),
      GoRoute(path: '/change-password', builder: (context, state) => signedIn(const ChangePasswordScreen())),
      ShellRoute(
        builder: (context, state, child) => signedIn(AppShell(location: state.uri.path, child: child)),
        routes: [
          GoRoute(path: '/profile', builder: (context, state) => const ProfileScreen()),
          GoRoute(path: '/notifications', builder: (context, state) => const NotificationsScreen()),
          GoRoute(path: '/reports', builder: (context, state) => const CitizenDashboardScreen()),
          GoRoute(path: '/reports/new', builder: (context, state) => const NewReportScreen()),
          GoRoute(
            path: '/reports/:id',
            builder: (context, state) => ReportDetailScreen(id: state.pathParameters['id']!, justSubmitted: state.extra == true),
          ),
          GoRoute(path: '/admin', builder: (context, state) => const AdminDashboardScreen()),
          GoRoute(
            path: '/admin/analytics',
            builder: (context, state) => AdminAnalyticsScreen(query: state.uri.queryParameters),
          ),
          GoRoute(
            path: '/admin/map',
            builder: (context, state) => AdminMapScreen(query: state.uri.queryParameters),
          ),
          GoRoute(
            path: '/admin/reports',
            builder: (context, state) => AdminReportsScreen(query: state.uri.queryParameters),
          ),
          GoRoute(
            path: '/admin/reports/:id',
            builder: (context, state) => AdminReportDetailScreen(id: state.pathParameters['id']!),
          ),
          GoRoute(path: '/admin/engineers', builder: (context, state) => const EngineersScreen()),
          GoRoute(
            path: '/admin/engineers/:id',
            builder: (context, state) => EngineerDetailScreen(id: state.pathParameters['id']!),
          ),
          GoRoute(path: '/engineer', builder: (context, state) => const EngineerDashboardScreen()),
          GoRoute(
            path: '/engineer/jobs/:id',
            builder: (context, state) => EngineerJobDetailScreen(id: state.pathParameters['id']!),
          ),
          GoRoute(path: '/engineer/history', builder: (context, state) => const EngineerHistoryScreen()),
          GoRoute(
            path: '/chat',
            builder: (context, state) => ChatScreen(withUserId: state.uri.queryParameters['with']),
          ),
        ],
      ),
    ],
  );
});
