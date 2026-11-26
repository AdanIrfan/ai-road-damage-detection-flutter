@Tags(['e2e'])
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:road_watch/core/api/api_client.dart';
import 'package:road_watch/core/api/api_error.dart';
import 'package:road_watch/core/api/refresh_lock.dart';
import 'package:road_watch/core/realtime/chat_socket.dart';
import 'package:road_watch/core/realtime/ws_connect_io.dart';
import 'package:road_watch/data/api/admin_api.dart';
import 'package:road_watch/data/api/auth_api.dart';
import 'package:road_watch/data/api/chat_api.dart';
import 'package:road_watch/data/api/engineer_api.dart';
import 'package:road_watch/data/api/notifications_api.dart';
import 'package:road_watch/data/api/photo_upload.dart';
import 'package:road_watch/data/api/reports_api.dart';
import 'package:road_watch/data/models/chat.dart';
import 'package:road_watch/data/models/notification.dart';
import 'package:road_watch/data/models/report.dart';
import 'package:road_watch/data/models/user.dart';

/// End-to-end test of the Flutter data layer against the REAL main backend (and AI service).
///
/// It uses the app's own ApiClient, repositories and chat socket client with the NATIVE session
/// transport (a cookie jar on dio, as on Android/iOS; in memory here because the Keychain/Keystore
/// storage needs a device). Every account has its own jar, like separate phones.
///
/// Never run against the owner's database: the runner script starts an API on its own port
/// against the `app_test` schema. Skipped unless E2E_API_BASE_URL is set.
final env = Platform.environment;
final apiBase = env['E2E_API_BASE_URL'];

class Device {
  Device(String name) : jar = CookieJar() {
    dio = Dio(BaseOptions(baseUrl: apiBase!))..interceptors.add(CookieManager(jar));
    api = ApiClient(dio, LocalRefreshLock());
    auth = AuthApi(api);
    reports = ReportsApi(api);
    admin = AdminApi(api);
    engineer = EngineerApi(api);
    chat = ChatApi(api);
    notifications = NotificationsApi(api);
  }

  final CookieJar jar;
  late final Dio dio;
  late final ApiClient api;
  late final AuthApi auth;
  late final ReportsApi reports;
  late final AdminApi admin;
  late final EngineerApi engineer;
  late final ChatApi chat;
  late final NotificationsApi notifications;

  Future<String?> cookieHeader(Uri uri) async {
    final cookies = await jar.loadForRequest(uri.replace(scheme: uri.scheme == 'wss' ? 'https' : 'http'));
    return cookies.isEmpty ? null : cookies.map((c) => '${c.name}=${c.value}').join('; ');
  }
}

/// A fresh valid mobile number (US 202-555-01xx test range, the same as the backend tests).
String testMobile(Random random, Set<String> taken) {
  while (true) {
    final number = '+120255501${random.nextInt(100).toString().padLeft(2, '0')}';
    if (taken.add(number)) return number;
  }
}

Future<String> otpFromLog(String number) async {
  final log = File(env['E2E_API_LOG']!);
  for (var i = 0; i < 50; i++) {
    final text = await log.readAsString();
    final matches = RegExp('to ${RegExp.escape(number)}: Your Road Damage verification code is (\\d{6})').allMatches(text).toList();
    if (matches.isNotEmpty) return matches.last.group(1)!;
    await Future<void>.delayed(const Duration(milliseconds: 200));
  }
  throw StateError('No OTP found in the API log for $number');
}

PhotoUpload photo(String envName) {
  final bytes = File(env[envName]!).readAsBytesSync();
  return PhotoUpload(bytes: bytes, mimeType: detectImageMime(bytes)!);
}

void main() {
  if (apiBase == null) {
    test('backend workflow (skipped: E2E_API_BASE_URL not set)', () {}, skip: 'Run tool/run_e2e.sh to test against a real backend.');
    return;
  }

  final citizen = Device('citizen');
  final admin = Device('admin');
  final engineer = Device('engineer');
  final random = Random();
  final taken = {env['E2E_ADMIN_MOBILE'] ?? ''};
  // Numbers from the fictional 202-555-01xx range; a number left by an earlier run is skipped.
  var citizenMobile = testMobile(random, taken);
  var engineerMobile = testMobile(random, taken);
  late String galleryReportId;
  late String liveReportId;
  late String engineerId;

  test('citizen registers, verifies the OTP from the (mock) SMS and logs in with cookies', () async {
    late OtpSent sent;
    for (var tries = 0; ; tries++) {
      try {
        sent = await citizen.auth.register(fullName: 'E2E Citizen', mobileNumber: citizenMobile, password: 'citizen-pass-1', confirmPassword: 'citizen-pass-1');
        break;
      } on ApiError catch (e) {
        if (e.code != 'MOBILE_ALREADY_REGISTERED' || tries > 40) rethrow;
        citizenMobile = testMobile(random, taken);
      }
    }
    expect(sent.mobileNumber, citizenMobile);
    // Unverified accounts cannot log in yet.
    await expectLater(citizen.auth.login(citizenMobile, 'citizen-pass-1'), throwsA(isA<ApiError>().having((e) => e.code, 'code', 'ACCOUNT_NOT_VERIFIED')));
    await citizen.auth.verifyOtp(citizenMobile, await otpFromLog(citizenMobile));
    final user = await citizen.auth.login(citizenMobile, 'citizen-pass-1');
    expect(user.role, UserRole.CITIZEN);
    final cookies = await citizen.jar.loadForRequest(Uri.parse('$apiBase/api/v1/auth/refresh'));
    expect(cookies.map((c) => c.name), containsAll(['access_token', 'refresh_token', 'csrf_token']));
    expect(cookies.every((c) => c.httpOnly), isTrue);
  });

  test('gallery report: the photo bytes reach the backend unchanged, so EXIF GPS is verified', () async {
    final report = await citizen.reports.submit(
      ReportDraft(
        captureMethod: CaptureMethod.GALLERY_UPLOAD,
        photo: photo('E2E_PHOTO_EXIF'),
        // About 300 m from the EXIF position written into the test photo.
        location: LatLngValue(double.parse(env['E2E_EXIF_LAT']!) + 0.0027, double.parse(env['E2E_EXIF_LON']!)),
        description: 'E2E gallery report',
      ),
    );
    galleryReportId = report.id;
    expect(report.status, ReportStatus.SUBMITTED);
    expect(report.location.verificationStatus, LocationVerificationStatus.VERIFIED);
    expect(report.location.exifDistanceMeters, inInclusiveRange(250, 350));
    expect(report.analysis.status, AiAnalysisStatus.COMPLETED, reason: 'the real AI service analysed the photo');
    final bytes = await citizen.api.getBytes(report.image!.url);
    expect(detectImageMime(bytes), 'image/jpeg', reason: 'metadata-free display copy');
  });

  test('live camera report with poor accuracy is flagged for review, never rejected', () async {
    final report = await citizen.reports.submit(
      ReportDraft(
        captureMethod: CaptureMethod.LIVE_CAMERA,
        photo: photo('E2E_PHOTO_PLAIN'),
        location: const LatLngValue(31.5204, 74.3587),
        gpsAccuracyMeters: 250,
      ),
    );
    liveReportId = report.id;
    expect(report.location.verificationStatus, LocationVerificationStatus.BROWSER_GPS);
    expect(report.location.needsReview, isTrue);
    final list = await citizen.reports.list(page: 1, pageSize: 10, sort: 'newest');
    expect(list.items.map((r) => r.id), containsAll([galleryReportId, liveReportId]));
    final summary = await citizen.reports.summary();
    expect(summary.byStatus[ReportStatus.SUBMITTED], 2);
  });

  test('a citizen cannot use admin endpoints (backend enforces roles)', () async {
    await expectLater(citizen.admin.dashboard(), throwsA(isA<ApiError>().having((e) => e.status, 'status', 403)));
  });

  test('an expired access cookie is refreshed silently (rotation in the native cookie jar)', () async {
    final before = (await citizen.jar.loadForRequest(Uri.parse('$apiBase/api/v1/auth/refresh'))).firstWhere((c) => c.name == 'refresh_token').value;
    // Make the access token unusable (as when it has expired); the refresh cookie stays untouched.
    final broken = Cookie('access_token', 'not-a-valid-jwt')
      ..path = '/api'
      ..httpOnly = true;
    await citizen.jar.saveFromResponse(Uri.parse('$apiBase/api/'), [broken]);
    final summary = await citizen.reports.summary();
    expect(summary.total, greaterThanOrEqualTo(2));
    final after = (await citizen.jar.loadForRequest(Uri.parse('$apiBase/api/v1/auth/refresh'))).firstWhere((c) => c.name == 'refresh_token').value;
    expect(after, isNot(before), reason: 'refresh tokens are single-use and rotated');
  });

  test('admin reviews, accepts, creates an engineer and assigns the report', () async {
    await admin.auth.login(env['E2E_ADMIN_MOBILE']!, env['E2E_ADMIN_PASSWORD']!);
    final dashboard = await admin.admin.dashboard();
    expect(dashboard.total, greaterThanOrEqualTo(2));
    final flagged = await admin.admin.list({'needsLocationReview': 'true', 'pageSize': '50'});
    expect(flagged.items.map((r) => r.id), contains(liveReportId));

    var detail = await admin.admin.get(galleryReportId);
    expect(detail.allowedActions.review, isTrue);
    expect(detail.citizen.mobileNumber, citizenMobile);
    expect(detail.location.exif, isNotNull);
    final reviewed = await admin.admin.review(galleryReportId);
    expect(reviewed.report.status, ReportStatus.UNDER_REVIEW);
    final accepted = await admin.admin.decide(galleryReportId, 'ACCEPT', 'Confirmed on the photo');
    expect(accepted.report.status, ReportStatus.ACCEPTED);
    expect(accepted.notification, 'sent', reason: 'mock SMS to the citizen');
    final corrected = await admin.admin.setSeverity(galleryReportId, SeverityLevel.HIGH);
    expect(corrected.report.severity.info.admin, SeverityLevel.HIGH);

    late User created;
    for (var tries = 0; ; tries++) {
      try {
        created = await admin.admin.createEngineer(fullName: 'E2E Engineer', mobileNumber: engineerMobile, temporaryPassword: 'temporary-pass-1');
        break;
      } on ApiError catch (e) {
        if (e.status != 409 || tries > 40) rethrow;
        engineerMobile = testMobile(random, taken);
      }
    }
    engineerId = created.id;
    expect(created.mustChangePassword, isTrue);
    final suggestions = await admin.admin.suggestions(galleryReportId);
    expect(suggestions.map((s) => s.id), contains(engineerId));
    final assigned = await admin.admin.assign(galleryReportId, engineerId);
    expect(assigned.report.assignment.currentAttempt, 1);
    expect(assigned.report.assignment.repairStatus, RepairStatus.PENDING);
    detail = assigned.report;
    expect(detail.allowedActions.assign, isTrue, reason: 'reassignment stays possible while accepted');
  });

  test('engineer must replace the temporary password, then sees only their job without citizen identity', () async {
    final user = await engineer.auth.login(engineerMobile, 'temporary-pass-1');
    expect(user.mustChangePassword, isTrue);
    await expectLater(engineer.engineer.list('active', 1), throwsA(isA<ApiError>().having((e) => e.code, 'code', 'PASSWORD_CHANGE_REQUIRED')));
    final changed = await engineer.auth.changePassword(
      currentPassword: 'temporary-pass-1',
      newPassword: 'engineer-pass-1',
      confirmNewPassword: 'engineer-pass-1',
    );
    expect(changed.mustChangePassword, isFalse);
    final jobs = await engineer.engineer.list('active', 1);
    expect(jobs.items.map((j) => j.id), [galleryReportId]);
    final raw = await engineer.dio.get<Map<String, dynamic>>('/api/v1/engineer/jobs/$galleryReportId');
    final text = raw.data.toString();
    expect(text.contains(citizenMobile), isFalse);
    expect(text.contains('E2E Citizen'), isFalse);
    expect(text.contains('exif'), isFalse);
    await expectLater(engineer.engineer.get(liveReportId), throwsA(isA<ApiError>().having((e) => e.status, 'status', 404)));
  });

  test('repair attempt 1, "needs more work", attempt 2 and admin confirmation', () async {
    var job = await engineer.engineer.setRepairStatus(galleryReportId, RepairStatus.WORKING, 1);
    expect(job.repair.status, RepairStatus.WORKING);
    await expectLater(
      engineer.engineer.setRepairStatus(galleryReportId, RepairStatus.COMPLETED, 1),
      throwsA(isA<ApiError>().having((e) => e.code, 'code', 'REPAIR_PHOTO_REQUIRED')),
    );
    expect(await engineer.engineer.addPhoto(galleryReportId, photo('E2E_PHOTO_PLAIN'), 1), 1);
    await engineer.engineer.addNote(galleryReportId, 'Filled and compacted', 1);
    job = await engineer.engineer.setRepairStatus(galleryReportId, RepairStatus.COMPLETED, 1);
    expect(job.repair.status, RepairStatus.COMPLETED);

    final feedback = await admin.admin.feedback(galleryReportId, 'Edges are still broken', 1);
    expect(feedback.report.allowedActions.confirmCompletion, isTrue);
    // An attempt number that is not the current one (a stale screen) is refused.
    await expectLater(engineer.engineer.addNote(galleryReportId, 'stale', 2), throwsA(isA<ApiError>().having((e) => e.status, 'status', 409)));
    job = await engineer.engineer.get(galleryReportId);
    expect(job.repair.latestFeedback?.note, 'Edges are still broken');
    job = await engineer.engineer.setRepairStatus(galleryReportId, RepairStatus.WORKING, 1, 'Reopening');
    expect(job.repair.currentAttempt, 2);
    expect(job.repair.currentAttemptPhotoCount, 0, reason: 'a new attempt never relies on earlier photos');
    await engineer.engineer.addPhoto(galleryReportId, photo('E2E_PHOTO_PLAIN'), 2);
    await engineer.engineer.setRepairStatus(galleryReportId, RepairStatus.COMPLETED, 2);

    final confirmed = await admin.admin.confirmCompletion(galleryReportId, 2, 'Checked on site');
    expect(confirmed.report.status, ReportStatus.COMPLETED);
    expect(confirmed.report.repairAttempts, hasLength(2));
    final photoBytes = await admin.api.getBytes(confirmed.report.repairAttempts.first.photos.first.image.url);
    expect(photoBytes, isNotEmpty);

    final history = await engineer.engineer.list('history', 1);
    expect(history.items.map((j) => j.id), contains(galleryReportId));
  });

  test('citizen sees the repaired report and in-app notifications; reads them', () async {
    final report = await citizen.reports.get(galleryReportId);
    expect(report.status, ReportStatus.COMPLETED);
    expect(report.repairProgress, RepairProgress.DONE);
    final page = await citizen.notifications.list();
    final types = page.items.map((n) => n.type).toSet();
    expect(types, containsAll([NotificationType.REPORT_SUBMITTED, NotificationType.REPORT_ACCEPTED, NotificationType.REPAIR_CONFIRMED]));
    expect(await citizen.notifications.unreadCount(), page.unread);
    final unread = await citizen.notifications.markRead(page.items.first.id);
    expect(unread, lessThanOrEqualTo(page.unread));
    expect(await citizen.notifications.markAllRead(), 0);
  });

  test('admin–engineer chat over the WebSocket with the native cookie + Origin handshake', () async {
    final conversation = await admin.chat.open(engineerId);
    final engineerConversation = (await engineer.chat.conversations()).firstWhere((c) => c.id == conversation.id);
    expect(engineerConversation.contact.role, UserRole.ADMIN);

    Future<(ChatSocketClient, StreamController<ChatMessage>, Completer<void>)> connect(Device device) async {
      // ignore: close_sinks (closed at the end of the test)
      final messages = StreamController<ChatMessage>.broadcast();
      final open = Completer<void>();
      final client = ChatSocketClient(
        ChatSocketEvents(
          onStatus: (status, _) {
            if (status == ConnectionStatus.open && !open.isCompleted) open.complete();
          },
          onConnected: () {},
          onMessage: messages.add,
          onAck: (_, m) => messages.add(m),
          onError: (_, code, text) => messages.addError(StateError('$code $text')),
        ),
        ChatSocketDeps(
          connect: () async {
            final uri = Uri.parse(apiBase!).replace(scheme: 'ws', path: chatWsPath);
            final cookie = await device.cookieHeader(uri);
            return connectWebSocket(uri, headers: {'Origin': env['E2E_WEB_ORIGIN']!, 'Cookie': ?cookie});
          },
          checkSession: () => device.auth.me(),
        ),
      )..start();
      await open.future.timeout(const Duration(seconds: 10));
      return (client, messages, open);
    }

    final (adminSocket, adminMessages, _) = await connect(admin);
    final (engineerSocket, engineerMessages, _) = await connect(engineer);
    final received = engineerMessages.stream.firstWhere((m) => m.body == 'Please check job $galleryReportId');
    final acked = adminMessages.stream.first;
    final clientId = adminSocket.send(conversation.id, 'Please check job $galleryReportId');
    final ack = await acked.timeout(const Duration(seconds: 10));
    expect(ack.clientId, clientId);
    final pushed = await received.timeout(const Duration(seconds: 10));
    expect(pushed.id, ack.id);
    // History over REST, and the engineer's chat notification row.
    final history = await engineer.chat.messages(conversation.id);
    expect(history.messages.map((m) => m.id), contains(ack.id));
    final notes = await engineer.notifications.list();
    expect(notes.items.any((n) => n.type == NotificationType.CHAT_MESSAGE && n.conversationId == conversation.id), isTrue);

    adminSocket.stop();
    engineerSocket.stop();
    await adminMessages.close();
    await engineerMessages.close();
  });

  test('a WebSocket without a session is refused; a citizen cannot chat', () async {
    final uri = Uri.parse(apiBase!).replace(scheme: 'ws', path: chatWsPath);
    final anonymous = connectWebSocket(uri, headers: {'Origin': env['E2E_WEB_ORIGIN']!});
    await expectLater(anonymous.ready, throwsA(anything));
    final cookie = await citizen.cookieHeader(uri);
    final citizenSocket = connectWebSocket(uri, headers: {'Origin': env['E2E_WEB_ORIGIN']!, 'Cookie': ?cookie});
    await expectLater(citizenSocket.ready, throwsA(anything));
    await expectLater(citizen.chat.contacts(), throwsA(isA<ApiError>().having((e) => e.status, 'status', 403)));
  });

  test('logout ends the session in the jar and on the server', () async {
    await citizen.auth.logout();
    await expectLater(citizen.reports.summary(), throwsA(isA<ApiError>().having((e) => e.status, 'status', 401)));
  });

  test('test accounts are handed to the browser check (test schema only)', () async {
    final out = env['E2E_ACCOUNTS_OUT'];
    if (out == null) return;
    final adminUser = await admin.auth.me();
    File(out).writeAsStringSync(
      jsonEncode({
        'citizenMobile': citizenMobile,
        'citizenPassword': 'citizen-pass-1',
        'engineerMobile': engineerMobile,
        'engineerPassword': 'engineer-pass-1',
        'engineerId': engineerId,
        'adminId': adminUser.id,
        'adminMobile': env['E2E_ADMIN_MOBILE'],
        'adminPassword': env['E2E_ADMIN_PASSWORD'],
      }),
    );
  });

  test('analytics and map return real counts for admins', () async {
    final analytics = await admin.admin.analytics();
    expect(analytics.total, greaterThanOrEqualTo(2));
    expect(analytics.byStatus[ReportStatus.COMPLETED], greaterThanOrEqualTo(1));
    final map = await admin.admin.map({'status': 'COMPLETED'});
    expect(map.points.map((p) => p.id), contains(galleryReportId));
    final status = await admin.admin.systemStatus();
    expect(status.status, 'online');
  });
}
