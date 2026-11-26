import 'package:intl/intl.dart';

import '../../data/models/report.dart';
import '../../data/models/user.dart';

/// Labels and wording, identical to the React app (components/reports/labels.ts, utils/format.ts,
/// features/citizen/citizenLabels.ts). Keeping the same words keeps the user-facing meaning.

const productName = 'RoadWatch';
const productTagline = 'Road maintenance';
const officialTitle =
    'AI-Powered Road Infrastructure Damage Detection, Severity Assessment and Maintenance Management System';

String roleLabel(UserRole role) => switch (role) {
      UserRole.CITIZEN => 'Citizen',
      UserRole.ADMIN => 'Administrator',
      UserRole.ENGINEER => 'Maintenance engineer',
    };

String accountStatusLabel(AccountStatus status) => switch (status) {
      AccountStatus.PENDING_VERIFICATION => 'Pending verification',
      AccountStatus.ACTIVE => 'Active',
      AccountStatus.DEACTIVATED => 'Deactivated',
    };

String reportStatusLabel(ReportStatus status) => switch (status) {
      ReportStatus.SUBMITTED => 'Submitted',
      ReportStatus.UNDER_REVIEW => 'Under review',
      ReportStatus.ACCEPTED => 'Accepted',
      ReportStatus.REJECTED => 'Rejected',
      ReportStatus.DELAYED => 'Delayed',
      ReportStatus.COMPLETED => 'Completed',
    };

String captureMethodLabel(CaptureMethod method) => switch (method) {
      CaptureMethod.LIVE_CAMERA => 'Live camera',
      CaptureMethod.GALLERY_UPLOAD => 'Gallery upload',
    };

/// Always shown with the word "estimated" where it is the automatic value: a heuristic, not an
/// engineering measurement (CLAUDE.md §6).
String severityLabel(SeverityLevel level) => switch (level) {
      SeverityLevel.LOW => 'Low',
      SeverityLevel.MEDIUM => 'Medium',
      SeverityLevel.HIGH => 'High',
    };

String locationStatusLabel(LocationVerificationStatus status) => switch (status) {
      LocationVerificationStatus.VERIFIED => 'Photo location matches',
      LocationVerificationStatus.MISMATCH => 'Photo location differs',
      LocationVerificationStatus.NO_METADATA => 'No location in photo',
      LocationVerificationStatus.NOT_CHECKED => 'Not checked',
      LocationVerificationStatus.BROWSER_GPS => 'Device GPS',
    };

String locationStatusHelp(LocationVerificationStatus status) => switch (status) {
      LocationVerificationStatus.VERIFIED => 'The location stored in your photo is close to the place you selected.',
      LocationVerificationStatus.MISMATCH =>
        'The location stored in your photo is far from the place you selected. An administrator will check it.',
      LocationVerificationStatus.NO_METADATA =>
        'Your photo has no location data (many apps remove it). An administrator will check the location.',
      LocationVerificationStatus.NOT_CHECKED => 'The location has not been checked yet.',
      LocationVerificationStatus.BROWSER_GPS => "The location was taken from your device's GPS when you took the photo.",
    };

String analysisStatusLabel(AiAnalysisStatus status) => switch (status) {
      AiAnalysisStatus.COMPLETED => 'Analysed',
      AiAnalysisStatus.FAILED => 'Analysis unavailable',
    };

String repairStatusLabel(RepairStatus status) => switch (status) {
      RepairStatus.PENDING => 'Pending',
      RepairStatus.WORKING => 'Working',
      RepairStatus.COMPLETED => 'Completed',
    };

String repairProgressLabel(RepairProgress progress) => switch (progress) {
      RepairProgress.NOT_ASSIGNED => 'Repair not scheduled yet',
      RepairProgress.SCHEDULED => 'Repair scheduled',
      RepairProgress.IN_PROGRESS => 'Repair in progress',
      RepairProgress.AWAITING_CONFIRMATION => 'Repair done, awaiting final check',
      RepairProgress.DONE => 'Repaired',
    };

String repairUpdateKindLabel(RepairUpdateKind kind) => switch (kind) {
      RepairUpdateKind.STATUS_CHANGE => 'Status change',
      RepairUpdateKind.NOTE => 'Note',
      RepairUpdateKind.ADMIN_FEEDBACK => 'Needs more work',
    };

/// "longitudinal_crack" → "Longitudinal crack". Class names come from the model.
String damageClassLabel(String className) {
  final words = className.replaceAll('_', ' ').trim();
  if (words.isEmpty) return words;
  return words[0].toUpperCase() + words.substring(1);
}

String formatConfidence(double confidence) => '${(confidence * 100).round()}%';

String formatDistance(double meters) =>
    meters < 1000 ? '${meters.round()} m' : '${(meters / 1000).toStringAsFixed(1)} km';

/// "Repair" status for admins: shows the current attempt as well.
String repairStatusWithAttempt(RepairStatus? status, int? attempt) {
  if (status == null) return 'Not assigned';
  return attempt != null && attempt > 1 ? '${repairStatusLabel(status)} (attempt $attempt)' : repairStatusLabel(status);
}

/// Short title for a report in lists: what was detected, or why nothing is shown.
String reportTitle(List<String> damageClasses, AiAnalysisStatus analysisStatus) {
  if (damageClasses.isNotEmpty) return damageClasses.map(damageClassLabel).join(', ');
  return analysisStatus == AiAnalysisStatus.FAILED ? 'Analysis unavailable' : 'No damage detected';
}

/// Short display reference, e.g. "RD-7F3A2C". Derived from the UUID for people to read and quote.
/// It is NOT an identifier: links, API calls and authorization always use the full UUID.
String reportRef(String id) => 'RD-${id.replaceAll('-', '').substring(0, 6).toUpperCase()}';

/// "3 d", "5 h", "12 min": how long ago something happened, for "waiting" columns.
String formatAge(DateTime at, {DateTime? now}) {
  final minutes = (now ?? DateTime.now()).difference(at).inMinutes.clamp(0, 1 << 31);
  if (minutes < 60) return '$minutes min';
  final hours = minutes ~/ 60;
  if (hours < 24) return '$hours h';
  return '${hours ~/ 24} d';
}

/// Medium date + short time in the device's local time zone, e.g. "Nov 26, 2026, 10:42 PM".
String formatDate(DateTime? at) {
  if (at == null) return '—';
  return DateFormat.yMMMd().add_jm().format(at.toLocal());
}

/// "12 min ago", "Yesterday", or a date.
String relativeTime(DateTime at, {DateTime? now}) {
  final minutes = (now ?? DateTime.now()).difference(at).inMinutes;
  if (minutes < 1) return 'Just now';
  if (minutes < 60) return '$minutes min ago';
  final hours = minutes ~/ 60;
  if (hours < 24) return '$hours h ago';
  if (hours < 48) return 'Yesterday';
  return DateFormat.MMMd().format(at.toLocal());
}

/// True once an engineer has been assigned (the citizen's "Repair" step has begun).
bool repairBegun(RepairProgress? progress) => progress != null && progress != RepairProgress.NOT_ASSIGNED;

/// One line in the citizen's words about where a report stands.
String citizenStageText(ReportStatus status, RepairProgress? progress) => switch (status) {
      ReportStatus.SUBMITTED => 'Waiting for an administrator to review it',
      ReportStatus.UNDER_REVIEW => 'Under review by an administrator',
      ReportStatus.DELAYED => 'Delayed · open to see the reason',
      ReportStatus.REJECTED => 'Not accepted · open to see the reason',
      ReportStatus.ACCEPTED => progress == null || progress == RepairProgress.NOT_ASSIGNED
          ? 'Accepted · repair not scheduled yet'
          : repairProgressLabel(progress),
      ReportStatus.COMPLETED => 'Repaired and confirmed',
    };

/// "45 min", "6.5 h" or "3.2 d": hours are awkward to read once they pass a day.
String formatHours(double hours) {
  if (hours < 1) return '${(hours * 60).round()} min';
  if (hours < 48) return '${hours.toStringAsFixed(1)} h';
  return '${(hours / 24).toStringAsFixed(1)} d';
}

String plural(int n, String noun) => '$n $noun${n == 1 ? '' : 's'}';

/// Reports still waiting for something; finished ones show their date instead of an age.
bool isOpenStatus(ReportStatus status) =>
    status == ReportStatus.SUBMITTED ||
    status == ReportStatus.UNDER_REVIEW ||
    status == ReportStatus.ACCEPTED ||
    status == ReportStatus.DELAYED;
