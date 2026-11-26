import 'package:flutter_test/flutter_test.dart';
import 'package:road_watch/core/format/labels.dart';
import 'package:road_watch/core/format/severity_explainer.dart';
import 'package:road_watch/data/models/admin.dart';
import 'package:road_watch/data/models/analytics.dart';
import 'package:road_watch/data/models/chat.dart';
import 'package:road_watch/data/models/engineer.dart';
import 'package:road_watch/data/models/notification.dart';
import 'package:road_watch/data/models/report.dart';
import 'package:road_watch/data/models/user.dart';

import '../support/fake_backend.dart';
import '../support/fixtures.dart';

void main() {
  group('models parse the backend JSON', () {
    test('User', () {
      final user = User.fromJson(userJson(role: 'ENGINEER', mustChangePassword: true));
      expect(user.role, UserRole.ENGINEER);
      expect(user.mustChangePassword, isTrue);
      expect(user.status, AccountStatus.ACTIVE);
    });

    test('citizen Report with detections and severity', () {
      final report = Report.fromJson(citizenReportJson(status: 'DELAYED', decisionReason: 'Waiting for budget', repairProgress: 'NOT_ASSIGNED'));
      expect(report.status, ReportStatus.DELAYED);
      expect(report.decisionReason, 'Waiting for budget');
      expect(report.repairProgress, RepairProgress.NOT_ASSIGNED);
      expect(report.analysis.detections.single.className, 'pothole');
      expect(report.analysis.estimatedSeverity, SeverityLevel.LOW);
      expect(report.location.verificationStatus, LocationVerificationStatus.VERIFIED);
      expect(report.image!.width, 1000);
    });

    test('AdminReport with assignment, history, attempts and allowed actions', () {
      final report = AdminReport.fromJson(adminReportJson());
      expect(report.citizen.mobileNumber, '+923001112223');
      expect(report.location.exif!.distanceMeters, 9500);
      expect(report.severity.info.effective, SeverityLevel.HIGH);
      expect(report.severity.info.ai, SeverityLevel.LOW);
      expect(report.assignment.assigned, isTrue);
      expect(report.assignment.repairStatus, RepairStatus.COMPLETED);
      expect(report.statusHistory, hasLength(3));
      expect(report.statusHistory.first.fromStatus, isNull);
      expect(report.repairAttempts.single.photos.single.image.url, contains('repair-photos'));
      expect(report.repairAttempts.single.updates.last.kind, RepairUpdateKind.ADMIN_FEEDBACK);
      expect(report.allowedActions.confirmCompletion, isTrue);
    });

    test('AdminReportListItem, including a possible-duplicate distance', () {
      final item = AdminReportListItem.fromJson(adminListItemJson(distanceMeters: 23.5));
      expect(item.citizen.fullName, 'Citizen One');
      expect(item.needsReview, isTrue);
      expect(item.distanceMeters, 23.5);
      final dupes = PossibleDuplicates.fromJson({
        'criteria': {'radiusMeters': 50, 'windowDays': 30},
        'matches': [adminListItemJson(distanceMeters: 12)],
      });
      expect(dupes.radiusMeters, 50);
      expect(dupes.matches.single.distanceMeters, 12);
    });

    test('EngineerJob carries no citizen identity and parses repair state', () {
      final json = engineerJobJson(photos: 2, feedback: 'Fix the edges');
      expect(json.containsKey('citizen'), isFalse, reason: 'the backend leaves citizen identity out for engineers');
      final job = EngineerJob.fromJson(json);
      expect(job.repair.status, RepairStatus.WORKING);
      expect(job.repair.allowedTransitions, [RepairStatus.COMPLETED]);
      expect(job.repair.currentAttemptPhotoCount, 2);
      expect(job.repair.latestFeedback!.note, 'Fix the edges');
    });

    test('AdminAnalytics with NONE severity and nullable turnaround', () {
      final a = AdminAnalytics.fromJson(analyticsJson());
      expect(a.total, 3);
      expect(a.bySeverity[null], 1);
      expect(a.bySeverity[SeverityLevel.HIGH], 1);
      expect(a.byClass.single.reports, 2);
      expect(a.toCompletion.medianHours, isNull);
      expect(a.granularity, AnalyticsGranularity.day);
      expect(a.repairProgress.total, 2);
    });

    test('notifications: unknown future types are kept, not crashed on', () {
      final known = AppNotification.fromJson(notificationJson());
      expect(known.type, NotificationType.REPORT_ACCEPTED);
      expect(known.unread, isTrue);
      final unknown = AppNotification.fromJson(notificationJson(type: 'SOMETHING_NEW'));
      expect(unknown.type, isNull);
    });

    test('a missing required field is a FormatException, not silent wrong data', () {
      final json = citizenReportJson()..remove('status');
      expect(() => Report.fromJson(json), throwsFormatException);
    });
  });

  group('chat message merging', () {
    ChatMessage msg(String id, String at) =>
        ChatMessage(id: id, conversationId: 'c', senderId: 's', clientId: 'k$id', body: 'b', createdAt: at);

    test('keeps oldest first and never duplicates a message seen by push and by catch-up', () {
      final merged = mergeMessages(
        [msg('2', '2026-11-22T10:00:01.000Z'), msg('1', '2026-11-22T10:00:00.000Z')],
        [msg('2', '2026-11-22T10:00:01.000Z'), msg('3', '2026-11-22T10:00:02.000Z')],
      );
      expect(merged.map((m) => m.id), ['1', '2', '3']);
    });
  });

  group('labels and wording (same as the React app)', () {
    test('report reference is display-only RD-XXXXXX from the UUID', () {
      expect(reportRef('7f3a2c10-0000-4000-8000-000000000001'), 'RD-7F3A2C');
    });

    test('titles and stages', () {
      expect(reportTitle(['longitudinal_crack', 'pothole'], AiAnalysisStatus.COMPLETED), 'Longitudinal crack, Pothole');
      expect(reportTitle([], AiAnalysisStatus.FAILED), 'Analysis unavailable');
      expect(reportTitle([], AiAnalysisStatus.COMPLETED), 'No damage detected');
      expect(citizenStageText(ReportStatus.ACCEPTED, RepairProgress.IN_PROGRESS), 'Repair in progress');
      expect(citizenStageText(ReportStatus.ACCEPTED, RepairProgress.NOT_ASSIGNED), 'Accepted · repair not scheduled yet');
      expect(repairStatusWithAttempt(RepairStatus.WORKING, 2), 'Working (attempt 2)');
    });

    test('ages, distances and hours', () {
      final now = DateTime.utc(2026, 11, 26, 12);
      expect(formatAge(now.subtract(const Duration(minutes: 12)), now: now), '12 min');
      expect(formatAge(now.subtract(const Duration(hours: 5)), now: now), '5 h');
      expect(formatAge(now.subtract(const Duration(days: 3)), now: now), '3 d');
      expect(formatDistance(334.2), '334 m');
      expect(formatDistance(9500), '9.5 km');
      expect(formatHours(0.5), '30 min');
      expect(formatHours(6.5), '6.5 h');
      expect(formatHours(72), '3.0 d');
      expect(relativeTime(now.subtract(const Duration(seconds: 20)), now: now), 'Just now');
      expect(relativeTime(now.subtract(const Duration(hours: 30)), now: now), 'Yesterday');
    });
  });

  group('severity explanation only explains the stored score', () {
    test('parts add up to the stored score → consistent breakdown', () {
      final d = Detection.fromJson(detectionJson(confidence: 0.69, areaFraction: 0.044));
      final b = explainSeverity([d], 0.03036);
      expect(b.consistent, isTrue);
      expect(b.parts.single.weight, 1.0);
    });

    test('parts that do not match (settings changed) → breakdown hidden', () {
      final d = Detection.fromJson(detectionJson(className: 'transverse_crack', confidence: 0.9, areaFraction: 0.2));
      expect(explainSeverity([d], 0.18).consistent, isFalse);
    });

    test('unknown damage classes are never down-weighted', () {
      expect(SeverityExplainer.classWeight('new_class'), 1.0);
    });
  });
}
