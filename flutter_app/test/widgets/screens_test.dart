import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:road_watch/data/models/user.dart';
import 'package:road_watch/features/admin/admin_report_detail_screen.dart';
import 'package:road_watch/features/auth/login_screen.dart';
import 'package:road_watch/features/citizen/citizen_dashboard_screen.dart';
import 'package:road_watch/features/citizen/new_report_screen.dart';
import 'package:road_watch/features/citizen/report_detail_screen.dart';
import 'package:road_watch/features/engineer/engineer_job_detail_screen.dart';
import 'package:road_watch/features/notifications/notifications_screen.dart';
import 'package:road_watch/shared/widgets/ui.dart';

import '../support/fake_backend.dart';
import '../support/fixtures.dart';
import '../support/test_app.dart';

/// A valid 1×1 PNG, served for every protected image request.
const pngPixel = [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01, //
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0xF8, 0xCF, 0xC0, 0xF0, //
  0x1F, 0x00, 0x05, 0x00, 0x01, 0xFF, 0x89, 0x99, 0x3D, 0x1D, 0x00, 0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
];

FakeBackend backendWithImages() {
  final b = FakeBackend()..on('GET /api/v1/auth/csrf', (_) => FakeResponse.ok({'csrfToken': 'csrf-1'}));
  for (final path in ['/api/v1/reports/r1/images/img1', '/api/v1/reports/r1/repair-photos/p1']) {
    b.on('GET $path', (_) => FakeResponse(200, null, bytes: pngPixel));
  }
  return b;
}

void main() {
  group('Login', () {
    testWidgets('wrong credentials show the server message and stay on the page', (tester) async {
      final backend = backendWithImages()
        ..on('POST /api/v1/auth/login', (_) => FakeResponse.error(401, 'INVALID_CREDENTIALS', 'Mobile number or password is incorrect.'));
      final nav = await pumpScreen(tester, const LoginScreen(), backend: backend, fullPage: true);
      await tester.enterText(find.byType(TextField).at(0), '+923001234567');
      await tester.enterText(find.byType(TextField).at(1), 'wrong-password');
      await tester.tap(find.text('Log in').last);
      await tester.pumpAndSettle();
      expect(find.text('Mobile number or password is incorrect.'), findsOneWidget);
      expect(nav, isEmpty);
      final login = backend.requests.firstWhere((r) => r.path == '/api/v1/auth/login');
      expect(login.body, {'mobileNumber': '+923001234567', 'password': 'wrong-password'});
      expect(login.headers['X-CSRF-Token'], 'csrf-1');
    });

    testWidgets('an unverified account is sent to verification with the number', (tester) async {
      final backend = backendWithImages()
        ..on('POST /api/v1/auth/login', (_) => FakeResponse.error(403, 'ACCOUNT_NOT_VERIFIED', 'Not verified', {'mobileNumber': '+923001234567'}));
      final nav = await pumpScreen(tester, const LoginScreen(), backend: backend, fullPage: true);
      await tester.enterText(find.byType(TextField).at(0), '+923001234567');
      await tester.enterText(find.byType(TextField).at(1), 'password1');
      await tester.tap(find.text('Log in').last);
      await tester.pumpAndSettle();
      expect(nav.single, '/verify?mobile=%2B923001234567');
    });

    testWidgets('success goes to the role home (or the safe return path)', (tester) async {
      final backend = backendWithImages()..on('POST /api/v1/auth/login', (_) => FakeResponse.ok({'user': userJson(role: 'ENGINEER')}));
      final nav = await pumpScreen(tester, const LoginScreen(), backend: backend, fullPage: true);
      await tester.enterText(find.byType(TextField).at(0), '+923001234567');
      await tester.enterText(find.byType(TextField).at(1), 'password1');
      await tester.tap(find.text('Log in').last);
      await tester.pumpAndSettle();
      expect(nav.single, '/engineer');
    });
  });

  group('Citizen report detail', () {
    testWidgets('shows the detection, the ESTIMATED severity, the delay reason and the location check', (tester) async {
      final backend = backendWithImages()
        ..on(
          'GET /api/v1/reports/r1',
          (_) => FakeResponse.ok({'report': citizenReportJson(id: 'r1', status: 'DELAYED', decisionReason: 'Waiting for the budget')}),
        );
      await pumpScreen(
        tester,
        const ReportDetailScreen(id: 'r1'),
        backend: backend,
        user: User.fromJson(userJson()),
      );
      await tester.pumpAndSettle();
      expect(find.text('Pothole'), findsWidgets);
      expect(find.text('69% confidence'), findsOneWidget);
      expect(find.bySemanticsLabel('Severity: Estimated low'), findsOneWidget);
      expect(find.textContaining('Waiting for the budget'), findsOneWidget);
      expect(find.text('Photo location matches'), findsOneWidget);
      expect(find.text('A report is never rejected automatically because of its location.'), findsOneWidget);
    });

    testWidgets('a failed analysis says so honestly and shows no severity', (tester) async {
      final backend = backendWithImages()
        ..on(
          'GET /api/v1/reports/r1',
          (_) => FakeResponse.ok({'report': citizenReportJson(id: 'r1', analysisStatus: 'FAILED', detections: [], severity: null, score: null)}),
        );
      await pumpScreen(
        tester,
        const ReportDetailScreen(id: 'r1'),
        backend: backend,
        user: User.fromJson(userJson()),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('The automatic analysis was not available'), findsOneWidget);
      expect(find.textContaining('Estimated'), findsNothing);
    });
  });

  group('Citizen dashboard', () {
    testWidgets('a failed load shows the error with "Try again" instead of crashing', (tester) async {
      final backend = backendWithImages()
        ..on('GET /api/v1/reports', (_) => FakeResponse.error(503, 'DATABASE_UNAVAILABLE', 'The service is temporarily unavailable.'))
        ..on('GET /api/v1/reports/summary', (_) => FakeResponse.error(503, 'DATABASE_UNAVAILABLE', 'The service is temporarily unavailable.'));
      await pumpScreen(tester, const CitizenDashboardScreen(), backend: backend, user: User.fromJson(userJson()));
      await tester.pumpAndSettle();
      expect(find.text('The service is temporarily unavailable.'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('New report', () {
    testWidgets('starts with the two capture methods', (tester) async {
      await pumpScreen(tester, const NewReportScreen(), backend: backendWithImages(), user: User.fromJson(userJson()), size: const Size(390, 900));
      await tester.pumpAndSettle();
      expect(find.text('Take a photo now'), findsOneWidget);
      expect(find.text('Upload from gallery'), findsOneWidget);
      expect(find.text('Step 1 of 3'), findsOneWidget);
    });
  });

  group('Admin report detail', () {
    testWidgets('offers exactly the actions the backend allows and sends the attempt with "confirm"', (tester) async {
      final backend = backendWithImages()
        ..on('GET /api/v1/admin/reports/r1', (_) => FakeResponse.ok({'report': adminReportJson()}))
        ..on(
          'GET /api/v1/admin/reports/r1/possible-duplicates',
          (_) => FakeResponse.ok({
            'criteria': {'radiusMeters': 50, 'windowDays': 30},
            'matches': [],
          }),
        )
        ..on(
          'POST /api/v1/admin/reports/r1/confirm-completion',
          (_) => FakeResponse.ok({
            'report': adminReportJson(
              status: 'COMPLETED',
              allowedActions: {'review': false, 'decide': false, 'assign': false, 'feedback': false, 'confirmCompletion': false},
            ),
            'notification': 'sent',
          }),
        );
      await pumpScreen(
        tester,
        const AdminReportDetailScreen(id: 'r1'),
        backend: backend,
        user: User.fromJson(userJson(role: 'ADMIN')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Confirm repair completed'), findsOneWidget);
      expect(find.text('Needs more work'), findsWidgets);
      expect(find.text('Reassign'), findsOneWidget);
      expect(find.text('Start review'), findsNothing);
      expect(find.text('Accept report'), findsNothing);
      // Admins see the citizen's contact details (engineers never do).
      expect(find.text('+923001112223'), findsOneWidget);
      expect(find.textContaining('9.5 km away'), findsOneWidget);

      await tester.tap(find.text('Confirm repair completed'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm completion'));
      await tester.pumpAndSettle();
      final confirm = backend.requests.firstWhere((r) => r.path.endsWith('/confirm-completion'));
      expect(confirm.body, {'expectedAttempt': 1});
      expect(find.text('This report is completed.'), findsOneWidget);
      expect(find.textContaining('The citizen has been notified by SMS.'), findsOneWidget);
    });

    testWidgets('reject requires a reason before anything is sent', (tester) async {
      final backend = backendWithImages()
        ..on(
          'GET /api/v1/admin/reports/r1',
          (_) => FakeResponse.ok({
            'report': adminReportJson(
              status: 'UNDER_REVIEW',
              assigned: false,
              allowedActions: {'review': false, 'decide': true, 'assign': false, 'feedback': false, 'confirmCompletion': false, 'retryAnalysis': false},
            ),
          }),
        )
        ..on('GET /api/v1/admin/reports/r1/possible-duplicates', (_) => FakeResponse.error(500, 'INTERNAL_ERROR'));
      await pumpScreen(
        tester,
        const AdminReportDetailScreen(id: 'r1'),
        backend: backend,
        user: User.fromJson(userJson(role: 'ADMIN')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reject').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reject').last);
      await tester.pumpAndSettle();
      expect(find.text('Reason is required.'), findsOneWidget);
      expect(backend.requests.where((r) => r.path.endsWith('/decision')), isEmpty);
    });
  });

  group('Engineer job detail', () {
    testWidgets('cannot complete without a photo of the current attempt; never shows citizen identity', (tester) async {
      final backend = backendWithImages()
        ..on('GET /api/v1/engineer/jobs/r1', (_) => FakeResponse.ok({'job': engineerJobJson(repairStatus: 'WORKING', photos: 0)}));
      await pumpScreen(
        tester,
        const EngineerJobDetailScreen(id: 'r1'),
        backend: backend,
        user: User.fromJson(userJson(role: 'ENGINEER')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Upload at least one photo of this attempt before marking it completed.'), findsOneWidget);
      final complete = tester.widget<AppButton>(find.widgetWithText(AppButton, 'Mark completed'));
      expect(complete.onPressed, isNull, reason: 'disabled until a photo of this attempt exists');
      expect(find.text('Citizen One'), findsNothing);
      expect(find.textContaining('+923001112223'), findsNothing);
    });

    testWidgets('starting work sends the attempt shown on screen', (tester) async {
      final backend = backendWithImages()
        ..on('GET /api/v1/engineer/jobs/r1', (_) => FakeResponse.ok({'job': engineerJobJson(repairStatus: 'PENDING')}))
        ..on('PATCH /api/v1/engineer/jobs/r1/repair-status', (_) => FakeResponse.ok({'job': engineerJobJson(repairStatus: 'WORKING')}));
      await pumpScreen(
        tester,
        const EngineerJobDetailScreen(id: 'r1'),
        backend: backend,
        user: User.fromJson(userJson(role: 'ENGINEER')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start work').last);
      await tester.pumpAndSettle();
      final patch = backend.requests.firstWhere((r) => r.method == 'PATCH');
      expect(patch.body, {'status': 'WORKING', 'expectedAttempt': 1});
      expect(find.text('Work started.'), findsOneWidget);
    });
  });

  group('Notifications', () {
    testWidgets('unread rows are marked and opening one marks it read and navigates for the role', (tester) async {
      final backend = backendWithImages()
        ..on(
          'GET /api/v1/notifications',
          (_) => FakeResponse.ok({
            'items': [notificationJson()],
            'page': 1,
            'pageSize': 20,
            'total': 1,
            'unread': 1,
          }),
        )
        ..on('GET /api/v1/notifications/unread-count', (_) => FakeResponse.ok({'unread': 1}))
        ..on('POST /api/v1/notifications/n1/read', (_) => FakeResponse.ok({'unread': 0}));
      final nav = await pumpScreen(tester, const NotificationsScreen(), backend: backend, user: User.fromJson(userJson()));
      await tester.pumpAndSettle();
      expect(find.text('1 unread'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'Report accepted, unread')), findsOneWidget);
      await tester.tap(find.text('Report accepted'));
      await tester.pumpAndSettle();
      expect(backend.count('POST /api/v1/notifications/n1/read'), 1);
      expect(nav.single, '/reports/r1');
    });
  });
}
