import 'json.dart';
import 'report.dart';

/// Admin views (mirror backend adminReport.service.ts / the React lib/reportTypes.ts).

class AdminAllowedActions {
  const AdminAllowedActions({
    required this.review,
    required this.decide,
    required this.assign,
    required this.feedback,
    required this.confirmCompletion,
    required this.retryAnalysis,
  });

  final bool review;
  final bool decide;
  final bool assign;
  final bool feedback;
  final bool confirmCompletion;
  final bool retryAnalysis;

  factory AdminAllowedActions.fromJson(dynamic value) {
    final json = asJson(value);
    return AdminAllowedActions(
      review: reqBool(json, 'review'),
      decide: reqBool(json, 'decide'),
      assign: reqBool(json, 'assign'),
      feedback: reqBool(json, 'feedback'),
      confirmCompletion: reqBool(json, 'confirmCompletion'),
      retryAnalysis: optBool(json, 'retryAnalysis') ?? false,
    );
  }
}

class AdminCitizen {
  const AdminCitizen({required this.id, required this.fullName, required this.mobileNumber, required this.status});

  final String id;
  final String fullName;
  final String mobileNumber;
  final String status;
}

class AdminExif {
  const AdminExif({required this.latitude, required this.longitude, required this.distanceMeters});

  final double latitude;
  final double longitude;
  final double? distanceMeters;
}

class AdminReportLocation {
  const AdminReportLocation({
    required this.latitude,
    required this.longitude,
    required this.gpsAccuracyMeters,
    required this.verificationStatus,
    required this.needsReview,
    required this.exif,
  });

  final double latitude;
  final double longitude;
  final double? gpsAccuracyMeters;
  final LocationVerificationStatus verificationStatus;
  final bool needsReview;
  final AdminExif? exif;

  LatLngValue get point => LatLngValue(latitude, longitude);
}

class AdminAnalysis {
  const AdminAnalysis({
    required this.status,
    required this.errorCode,
    required this.analyzedAt,
    required this.model,
    required this.detections,
    required this.severityScore,
  });

  final AiAnalysisStatus status;
  final String? errorCode;
  final DateTime? analyzedAt;
  final String? model;
  final List<Detection> detections;
  final double? severityScore;
}

class AdminSeverity {
  const AdminSeverity({required this.info, required this.adminSetBy, required this.adminSetAt});

  final SeverityInfo info;
  final PersonRef? adminSetBy;
  final DateTime? adminSetAt;
}

class AssignedEngineer {
  const AssignedEngineer({
    required this.id,
    required this.fullName,
    required this.mobileNumber,
    required this.status,
    required this.mustChangePassword,
  });

  final String id;
  final String fullName;
  final String mobileNumber;
  final String status;
  final bool mustChangePassword;
}

class AdminAssignment {
  const AdminAssignment({
    required this.assigned,
    required this.engineer,
    required this.assignedAt,
    required this.repairStatus,
    required this.repairStatusUpdatedAt,
    required this.currentAttempt,
  });

  final bool assigned;
  final AssignedEngineer? engineer;
  final DateTime? assignedAt;
  final RepairStatus? repairStatus;
  final DateTime? repairStatusUpdatedAt;
  final int? currentAttempt;
}

class StatusHistoryEntry {
  const StatusHistoryEntry({
    required this.id,
    required this.fromStatus,
    required this.toStatus,
    required this.note,
    required this.changedBy,
    required this.createdAt,
  });

  final String id;
  final ReportStatus? fromStatus;
  final ReportStatus toStatus;
  final String? note;
  final PersonRef? changedBy;
  final DateTime createdAt;
}

class AssignmentHistoryEntry {
  const AssignmentHistoryEntry({
    required this.id,
    required this.attempt,
    required this.reason,
    required this.engineer,
    required this.previousEngineer,
    required this.assignedBy,
    required this.createdAt,
  });

  final String id;
  final int attempt;
  final String? reason;
  final PersonRef engineer;
  final PersonRef? previousEngineer;
  final PersonRef assignedBy;
  final DateTime createdAt;
}

class AdminReport {
  const AdminReport({
    required this.id,
    required this.status,
    required this.captureMethod,
    required this.description,
    required this.createdAt,
    required this.updatedAt,
    required this.citizen,
    required this.location,
    required this.analysis,
    required this.severity,
    required this.image,
    required this.assignment,
    required this.statusHistory,
    required this.assignmentHistory,
    required this.repairAttempts,
    required this.allowedActions,
  });

  final String id;
  final ReportStatus status;
  final CaptureMethod captureMethod;
  final String? description;
  final DateTime createdAt;
  final DateTime updatedAt;
  final AdminCitizen citizen;
  final AdminReportLocation location;
  final AdminAnalysis analysis;
  final AdminSeverity severity;
  final ReportImage? image;
  final AdminAssignment assignment;
  final List<StatusHistoryEntry> statusHistory;
  final List<AssignmentHistoryEntry> assignmentHistory;
  final List<RepairAttempt> repairAttempts;
  final AdminAllowedActions allowedActions;

  factory AdminReport.fromJson(dynamic value) {
    final json = asJson(value);
    final citizen = reqObject(json, 'citizen');
    final location = reqObject(json, 'location');
    final exif = optObject(location, 'exif');
    final analysis = reqObject(json, 'analysis');
    final severity = reqObject(json, 'severity');
    final assignment = reqObject(json, 'assignment');
    final engineer = optObject(assignment, 'engineer');
    return AdminReport(
      id: reqString(json, 'id'),
      status: parseReqEnum(ReportStatus.values, json, 'status'),
      captureMethod: parseReqEnum(CaptureMethod.values, json, 'captureMethod'),
      description: optString(json, 'description'),
      createdAt: reqDate(json, 'createdAt'),
      updatedAt: reqDate(json, 'updatedAt'),
      citizen: AdminCitizen(
        id: reqString(citizen, 'id'),
        fullName: reqString(citizen, 'fullName'),
        mobileNumber: reqString(citizen, 'mobileNumber'),
        status: reqString(citizen, 'status'),
      ),
      location: AdminReportLocation(
        latitude: reqDouble(location, 'latitude'),
        longitude: reqDouble(location, 'longitude'),
        gpsAccuracyMeters: optDouble(location, 'gpsAccuracyMeters'),
        verificationStatus: parseReqEnum(LocationVerificationStatus.values, location, 'verificationStatus'),
        needsReview: reqBool(location, 'needsReview'),
        exif: exif == null
            ? null
            : AdminExif(
                latitude: reqDouble(exif, 'latitude'),
                longitude: reqDouble(exif, 'longitude'),
                distanceMeters: optDouble(exif, 'distanceMeters'),
              ),
      ),
      analysis: AdminAnalysis(
        status: parseReqEnum(AiAnalysisStatus.values, analysis, 'status'),
        errorCode: optString(analysis, 'errorCode'),
        analyzedAt: optDate(analysis, 'analyzedAt'),
        model: optString(analysis, 'model'),
        detections: reqList(analysis, 'detections', Detection.fromJson),
        severityScore: optDouble(analysis, 'severityScore'),
      ),
      severity: AdminSeverity(
        info: SeverityInfo.fromJson(severity),
        adminSetBy: PersonRef.maybe(severity['adminSetBy']),
        adminSetAt: optDate(severity, 'adminSetAt'),
      ),
      image: ReportImage.maybe(json['image']),
      assignment: AdminAssignment(
        assigned: reqString(assignment, 'status') == 'ASSIGNED',
        engineer: engineer == null
            ? null
            : AssignedEngineer(
                id: reqString(engineer, 'id'),
                fullName: reqString(engineer, 'fullName'),
                mobileNumber: reqString(engineer, 'mobileNumber'),
                status: reqString(engineer, 'status'),
                mustChangePassword: reqBool(engineer, 'mustChangePassword'),
              ),
        assignedAt: optDate(assignment, 'assignedAt'),
        repairStatus: parseOptEnum(RepairStatus.values, assignment, 'repairStatus'),
        repairStatusUpdatedAt: optDate(assignment, 'repairStatusUpdatedAt'),
        currentAttempt: optInt(assignment, 'currentAttempt'),
      ),
      statusHistory: reqList(json, 'statusHistory', (e) {
        final entry = asJson(e);
        return StatusHistoryEntry(
          id: reqString(entry, 'id'),
          fromStatus: parseOptEnum(ReportStatus.values, entry, 'fromStatus'),
          toStatus: parseReqEnum(ReportStatus.values, entry, 'toStatus'),
          note: optString(entry, 'note'),
          changedBy: PersonRef.maybe(entry['changedBy']),
          createdAt: reqDate(entry, 'createdAt'),
        );
      }),
      assignmentHistory: reqList(json, 'assignmentHistory', (e) {
        final entry = asJson(e);
        return AssignmentHistoryEntry(
          id: reqString(entry, 'id'),
          attempt: reqInt(entry, 'attempt'),
          reason: optString(entry, 'reason'),
          engineer: PersonRef.fromJson(entry['engineer']),
          previousEngineer: PersonRef.maybe(entry['previousEngineer']),
          assignedBy: PersonRef.fromJson(entry['assignedBy']),
          createdAt: reqDate(entry, 'createdAt'),
        );
      }),
      repairAttempts: reqList(json, 'repairAttempts', RepairAttempt.fromJson),
      allowedActions: AdminAllowedActions.fromJson(json['allowedActions']),
    );
  }
}

class AdminReportListItem {
  const AdminReportListItem({
    required this.id,
    required this.status,
    required this.captureMethod,
    required this.createdAt,
    required this.description,
    required this.citizen,
    required this.severity,
    required this.analysisStatus,
    required this.detectionCount,
    required this.damageClasses,
    required this.verificationStatus,
    required this.needsReview,
    required this.location,
    required this.engineer,
    required this.repairStatus,
    required this.currentAttempt,
    required this.image,
    this.distanceMeters,
  });

  final String id;
  final ReportStatus status;
  final CaptureMethod captureMethod;
  final DateTime createdAt;
  final String? description;
  final PersonRef citizen;
  final SeverityInfo severity;
  final AiAnalysisStatus analysisStatus;
  final int detectionCount;
  final List<String> damageClasses;
  final LocationVerificationStatus verificationStatus;
  final bool needsReview;
  final LatLngValue location;
  final PersonRef? engineer;
  final RepairStatus? repairStatus;
  final int? currentAttempt;
  final ReportImage? image;

  /// Only for possible-duplicate matches.
  final double? distanceMeters;

  factory AdminReportListItem.fromJson(dynamic value) {
    final json = asJson(value);
    final analysis = reqObject(json, 'analysis');
    final location = reqObject(json, 'location');
    final assignment = reqObject(json, 'assignment');
    return AdminReportListItem(
      id: reqString(json, 'id'),
      status: parseReqEnum(ReportStatus.values, json, 'status'),
      captureMethod: parseReqEnum(CaptureMethod.values, json, 'captureMethod'),
      createdAt: reqDate(json, 'createdAt'),
      description: optString(json, 'description'),
      citizen: PersonRef.fromJson(json['citizen']),
      severity: SeverityInfo.fromJson(json['severity']),
      analysisStatus: parseReqEnum(AiAnalysisStatus.values, analysis, 'status'),
      detectionCount: reqInt(analysis, 'detectionCount'),
      damageClasses: stringList(analysis, 'damageClasses'),
      verificationStatus: parseReqEnum(LocationVerificationStatus.values, location, 'verificationStatus'),
      needsReview: reqBool(location, 'needsReview'),
      location: LatLngValue(reqDouble(location, 'latitude'), reqDouble(location, 'longitude')),
      engineer: PersonRef.maybe(assignment['engineer']),
      repairStatus: parseOptEnum(RepairStatus.values, assignment, 'repairStatus'),
      currentAttempt: optInt(assignment, 'currentAttempt'),
      image: ReportImage.maybe(json['image']),
      distanceMeters: optDouble(json, 'distanceMeters'),
    );
  }
}

/// Severity counts include "NONE" (no estimate). Keyed by `null` for NONE.
Map<SeverityLevel?, int> severityCounts(Json json, String key) {
  final source = reqObject(json, key);
  return {
    SeverityLevel.HIGH: (source['HIGH'] as num?)?.toInt() ?? 0,
    SeverityLevel.MEDIUM: (source['MEDIUM'] as num?)?.toInt() ?? 0,
    SeverityLevel.LOW: (source['LOW'] as num?)?.toInt() ?? 0,
    null: (source['NONE'] as num?)?.toInt() ?? 0,
  };
}

class DashboardQueues {
  const DashboardQueues({
    required this.awaitingReview,
    required this.underReview,
    required this.delayed,
    required this.awaitingAssignment,
    required this.inProgress,
    required this.awaitingConfirmation,
    required this.locationFlagged,
    required this.aiFailed,
    required this.jobsOnDeactivatedEngineers,
  });

  final int awaitingReview;
  final int underReview;
  final int delayed;
  final int awaitingAssignment;
  final int inProgress;
  final int awaitingConfirmation;
  final int locationFlagged;
  final int aiFailed;
  final int jobsOnDeactivatedEngineers;
}

class AdminDashboard {
  const AdminDashboard({
    required this.total,
    required this.byStatus,
    required this.bySeverity,
    required this.queues,
    required this.activeEngineers,
    required this.recent,
  });

  final int total;
  final Map<ReportStatus, int> byStatus;
  final Map<SeverityLevel?, int> bySeverity;
  final DashboardQueues queues;
  final int activeEngineers;
  final List<AdminReportListItem> recent;

  factory AdminDashboard.fromJson(dynamic value) {
    final json = asJson(value);
    final q = reqObject(json, 'queues');
    return AdminDashboard(
      total: reqInt(json, 'total'),
      byStatus: countMap(json, 'byStatus', ReportStatus.values, (s) => s.name),
      bySeverity: severityCounts(json, 'bySeverity'),
      queues: DashboardQueues(
        awaitingReview: reqInt(q, 'awaitingReview'),
        underReview: reqInt(q, 'underReview'),
        delayed: reqInt(q, 'delayed'),
        awaitingAssignment: reqInt(q, 'awaitingAssignment'),
        inProgress: reqInt(q, 'inProgress'),
        awaitingConfirmation: reqInt(q, 'awaitingConfirmation'),
        locationFlagged: reqInt(q, 'locationFlagged'),
        aiFailed: reqInt(q, 'aiFailed'),
        jobsOnDeactivatedEngineers: reqInt(q, 'jobsOnDeactivatedEngineers'),
      ),
      activeEngineers: reqInt(json, 'activeEngineers'),
      recent: reqList(json, 'recent', AdminReportListItem.fromJson),
    );
  }
}

/// An admin action's result; `notification` is present when a citizen SMS was due.
class AdminActionResult {
  const AdminActionResult({required this.report, required this.notification});

  final AdminReport report;

  /// "sent", "failed" or null.
  final String? notification;

  factory AdminActionResult.fromJson(dynamic value) {
    final json = asJson(value);
    return AdminActionResult(report: AdminReport.fromJson(json['report']), notification: optString(json, 'notification'));
  }
}

class EngineerSuggestion {
  const EngineerSuggestion({
    required this.id,
    required this.fullName,
    required this.mobileNumber,
    required this.openJobs,
    required this.mustChangePassword,
    required this.isCurrent,
  });

  final String id;
  final String fullName;
  final String mobileNumber;
  final int openJobs;
  final bool mustChangePassword;
  final bool isCurrent;

  factory EngineerSuggestion.fromJson(dynamic value) {
    final json = asJson(value);
    return EngineerSuggestion(
      id: reqString(json, 'id'),
      fullName: reqString(json, 'fullName'),
      mobileNumber: reqString(json, 'mobileNumber'),
      openJobs: reqInt(json, 'openJobs'),
      mustChangePassword: reqBool(json, 'mustChangePassword'),
      isCurrent: reqBool(json, 'isCurrent'),
    );
  }
}

class PossibleDuplicates {
  const PossibleDuplicates({required this.radiusMeters, required this.windowDays, required this.matches});

  final int radiusMeters;
  final int windowDays;
  final List<AdminReportListItem> matches;

  factory PossibleDuplicates.fromJson(dynamic value) {
    final json = asJson(value);
    final criteria = reqObject(json, 'criteria');
    return PossibleDuplicates(
      radiusMeters: reqInt(criteria, 'radiusMeters'),
      windowDays: reqInt(criteria, 'windowDays'),
      matches: reqList(json, 'matches', AdminReportListItem.fromJson),
    );
  }
}

class MapPointsResult {
  const MapPointsResult({required this.points, required this.total, required this.truncated});

  final List<AdminReportListItem> points;
  final int total;
  final bool truncated;

  factory MapPointsResult.fromJson(dynamic value) {
    final json = asJson(value);
    return MapPointsResult(
      points: reqList(json, 'points', AdminReportListItem.fromJson),
      total: reqInt(json, 'total'),
      truncated: reqBool(json, 'truncated'),
    );
  }
}

class AiHealth {
  const AiHealth({required this.status, required this.modelLoaded});

  /// "online", "offline" or "not_configured".
  final String status;
  final bool? modelLoaded;

  factory AiHealth.fromJson(dynamic value) {
    final json = asJson(value);
    return AiHealth(status: reqString(json, 'status'), modelLoaded: optBool(json, 'modelLoaded'));
  }
}
