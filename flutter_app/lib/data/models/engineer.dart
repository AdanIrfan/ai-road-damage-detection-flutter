import 'json.dart';
import 'report.dart';

/// Engineer views (mirror backend engineerJob.service.ts). They never contain the citizen's
/// identity or the photo's EXIF location: the backend leaves them out (CLAUDE.md §7.3).

class JobFeedback {
  const JobFeedback({required this.note, required this.createdAt});

  final String? note;
  final DateTime createdAt;
}

class JobRepair {
  const JobRepair({
    required this.status,
    required this.statusUpdatedAt,
    required this.currentAttempt,
    required this.currentAttemptPhotoCount,
    required this.maxPhotosPerAttempt,
    required this.canUploadPhotos,
    required this.allowedTransitions,
    required this.latestFeedback,
  });

  final RepairStatus? status;
  final DateTime? statusUpdatedAt;
  final int? currentAttempt;
  final int currentAttemptPhotoCount;
  final int maxPhotosPerAttempt;
  final bool canUploadPhotos;

  /// "WORKING" and/or "COMPLETED", decided by the backend.
  final List<RepairStatus> allowedTransitions;
  final JobFeedback? latestFeedback;
}

class EngineerJob {
  const EngineerJob({
    required this.id,
    required this.status,
    required this.description,
    required this.createdAt,
    required this.assignedAt,
    required this.location,
    required this.gpsAccuracyMeters,
    required this.severity,
    required this.analysisStatus,
    required this.detections,
    required this.image,
    required this.repair,
    required this.attempts,
  });

  final String id;
  final ReportStatus status;
  final String? description;
  final DateTime createdAt;
  final DateTime? assignedAt;
  final LatLngValue location;
  final double? gpsAccuracyMeters;
  final SeverityInfo severity;
  final AiAnalysisStatus analysisStatus;
  final List<Detection> detections;
  final ReportImage? image;
  final JobRepair repair;
  final List<RepairAttempt> attempts;

  factory EngineerJob.fromJson(dynamic value) {
    final json = asJson(value);
    final location = reqObject(json, 'location');
    final analysis = reqObject(json, 'analysis');
    final repair = reqObject(json, 'repair');
    final feedback = optObject(repair, 'latestFeedback');
    return EngineerJob(
      id: reqString(json, 'id'),
      status: parseReqEnum(ReportStatus.values, json, 'status'),
      description: optString(json, 'description'),
      createdAt: reqDate(json, 'createdAt'),
      assignedAt: optDate(json, 'assignedAt'),
      location: LatLngValue(reqDouble(location, 'latitude'), reqDouble(location, 'longitude')),
      gpsAccuracyMeters: optDouble(location, 'gpsAccuracyMeters'),
      severity: SeverityInfo.fromJson(json['severity']),
      analysisStatus: parseReqEnum(AiAnalysisStatus.values, analysis, 'status'),
      detections: reqList(analysis, 'detections', Detection.fromJson),
      image: ReportImage.maybe(json['image']),
      repair: JobRepair(
        status: parseOptEnum(RepairStatus.values, repair, 'status'),
        statusUpdatedAt: optDate(repair, 'statusUpdatedAt'),
        currentAttempt: optInt(repair, 'currentAttempt'),
        currentAttemptPhotoCount: reqInt(repair, 'currentAttemptPhotoCount'),
        maxPhotosPerAttempt: reqInt(repair, 'maxPhotosPerAttempt'),
        canUploadPhotos: reqBool(repair, 'canUploadPhotos'),
        allowedTransitions: reqList(repair, 'allowedTransitions', (e) => RepairStatus.values.byName('$e')),
        latestFeedback: feedback == null ? null : JobFeedback(note: optString(feedback, 'note'), createdAt: reqDate(feedback, 'createdAt')),
      ),
      attempts: reqList(json, 'attempts', RepairAttempt.fromJson),
    );
  }
}

class EngineerJobListItem {
  const EngineerJobListItem({
    required this.id,
    required this.status,
    required this.description,
    required this.createdAt,
    required this.assignedAt,
    required this.repairStatus,
    required this.currentAttempt,
    required this.severity,
    required this.damageClasses,
    required this.needsMoreWork,
    required this.location,
    required this.image,
  });

  final String id;
  final ReportStatus status;
  final String? description;
  final DateTime createdAt;
  final DateTime? assignedAt;
  final RepairStatus? repairStatus;
  final int? currentAttempt;
  final SeverityLevel? severity;
  final List<String> damageClasses;
  final bool needsMoreWork;
  final LatLngValue location;
  final ReportImage? image;

  factory EngineerJobListItem.fromJson(dynamic value) {
    final json = asJson(value);
    final location = reqObject(json, 'location');
    return EngineerJobListItem(
      id: reqString(json, 'id'),
      status: parseReqEnum(ReportStatus.values, json, 'status'),
      description: optString(json, 'description'),
      createdAt: reqDate(json, 'createdAt'),
      assignedAt: optDate(json, 'assignedAt'),
      repairStatus: parseOptEnum(RepairStatus.values, json, 'repairStatus'),
      currentAttempt: optInt(json, 'currentAttempt'),
      severity: parseOptEnum(SeverityLevel.values, json, 'severity'),
      damageClasses: stringList(json, 'damageClasses'),
      needsMoreWork: reqBool(json, 'needsMoreWork'),
      location: LatLngValue(reqDouble(location, 'latitude'), reqDouble(location, 'longitude')),
      image: ReportImage.maybe(json['image']),
    );
  }
}

class EngineerSummary {
  const EngineerSummary({
    required this.active,
    required this.awaitingConfirmation,
    required this.completed,
    required this.needsMoreWork,
  });

  final int active;
  final int awaitingConfirmation;
  final int completed;
  final int needsMoreWork;

  factory EngineerSummary.fromJson(dynamic value) {
    final json = asJson(value);
    return EngineerSummary(
      active: reqInt(json, 'active'),
      awaitingConfirmation: reqInt(json, 'awaitingConfirmation'),
      completed: reqInt(json, 'completed'),
      needsMoreWork: reqInt(json, 'needsMoreWork'),
    );
  }
}
