import 'package:flutter_test/flutter_test.dart';
import 'package:road_watch/core/auth/auth_controller.dart';
import 'package:road_watch/core/routing/app_router.dart';
import 'package:road_watch/data/models/user.dart';
import 'package:road_watch/shared/layout/app_shell.dart';

import '../support/fake_backend.dart';

Authenticated as(String role, {bool mustChangePassword = false}) => Authenticated(User.fromJson(userJson(role: role, mustChangePassword: mustChangePassword)));

String? go(AuthState auth, String location) => authRedirect(auth, Uri.parse(location));

void main() {
  group('route guards (same rules as the React RequireAuth/RequireRole/PublicOnly/HomeRedirect)', () {
    test('while the session is being checked nothing redirects (screens show a spinner)', () {
      expect(go(const AuthLoading(), '/admin'), isNull);
    });

    test('when the server was unreachable nothing redirects either (no login form for a possibly signed-in user)', () {
      for (final path in ['/', '/login', '/reports', '/admin/reports?status=SUBMITTED', '/engineer', '/profile']) {
        expect(go(const ServerUnreachable(), path), isNull, reason: path);
      }
    });

    test('visitors see the landing page and auth pages; protected pages go to login with a return path', () {
      expect(go(const Anonymous(), '/'), isNull);
      expect(go(const Anonymous(), '/login'), isNull);
      expect(go(const Anonymous(), '/register'), isNull);
      expect(go(const Anonymous(), '/verify?mobile=%2B92300'), isNull);
      expect(go(const Anonymous(), '/admin/reports?status=SUBMITTED'), '/login?from=%2Fadmin%2Freports%3Fstatus%3DSUBMITTED');
      expect(go(const Anonymous(), '/profile'), startsWith('/login'));
      expect(go(const Anonymous(), '/change-password'), startsWith('/login'));
    });

    test('logged-in users are sent from /, /login and /register to their role home', () {
      expect(go(as('ADMIN'), '/'), '/admin');
      expect(go(as('CITIZEN'), '/login'), '/reports');
      expect(go(as('ENGINEER'), '/register'), '/engineer');
    });

    test('each role is kept out of other roles\' pages', () {
      expect(go(as('CITIZEN'), '/admin/reports'), '/reports');
      expect(go(as('CITIZEN'), '/engineer/jobs/x'), '/reports');
      expect(go(as('CITIZEN'), '/chat'), '/reports');
      expect(go(as('ENGINEER'), '/reports/x'), '/engineer');
      expect(go(as('ENGINEER'), '/admin'), '/engineer');
      expect(go(as('ADMIN'), '/reports/new'), '/admin');
      expect(go(as('ADMIN'), '/engineer'), '/admin');
    });

    test('allowed pages pass', () {
      expect(go(as('CITIZEN'), '/reports/new'), isNull);
      expect(go(as('ADMIN'), '/admin/reports/abc'), isNull);
      expect(go(as('ADMIN'), '/chat?with=e1'), isNull);
      expect(go(as('ENGINEER'), '/chat'), isNull);
      expect(go(as('ENGINEER'), '/engineer/history'), isNull);
      for (final role in ['CITIZEN', 'ADMIN', 'ENGINEER']) {
        expect(go(as(role), '/profile'), isNull);
        expect(go(as(role), '/notifications'), isNull);
      }
    });

    test('a temporary password forces /change-password everywhere', () {
      expect(go(as('ENGINEER', mustChangePassword: true), '/engineer'), '/change-password');
      expect(go(as('ENGINEER', mustChangePassword: true), '/profile'), '/change-password');
      expect(go(as('ENGINEER', mustChangePassword: true), '/change-password'), isNull);
    });

    test('the login return path never leaves the app (no open redirect)', () {
      expect(safeReturnPath('/admin/reports'), '/admin/reports');
      expect(safeReturnPath('//evil.example'), isNull);
      expect(safeReturnPath('https://evil.example'), isNull);
      expect(safeReturnPath(r'/\evil.example'), isNull);
      expect(safeReturnPath(null), isNull);
    });
  });

  group('navigation', () {
    test('each role sees only its own items, like the React shell', () {
      List<String> labels(UserRole role) => navItems.where((i) => i.roles.contains(role)).map((i) => i.label).toList();
      expect(labels(UserRole.CITIZEN), ['My reports', 'Report damage', 'Profile']);
      expect(labels(UserRole.ENGINEER), ['My jobs', 'History', 'Messages', 'Profile']);
      expect(labels(UserRole.ADMIN), ['Dashboard', 'Reports', 'Map', 'Analytics', 'Engineers', 'Messages', 'Profile']);
    });

    test('the longest matching path is highlighted', () {
      final admin = navItems.where((i) => i.roles.contains(UserRole.ADMIN)).toList();
      expect(activeNavPath(admin, '/admin/reports/123'), '/admin/reports');
      expect(activeNavPath(admin, '/admin'), '/admin');
      final citizen = navItems.where((i) => i.roles.contains(UserRole.CITIZEN)).toList();
      expect(activeNavPath(citizen, '/reports/new'), '/reports/new');
      expect(activeNavPath(citizen, '/reports/abc'), '/reports');
    });
  });
}
