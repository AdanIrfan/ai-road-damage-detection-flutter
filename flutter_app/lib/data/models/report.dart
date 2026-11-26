import 'json.dart';

/// Report types shared by citizen, admin and engineer screens.
/// Mirror backend/api/src/services/reportViews.ts (and the React lib/reportTypes.ts).
/// Enum value names equal the backend's strings, so they map with `values.byName`.
enum ReportStatus { SUBMITTED, UNDER_REVIEW, ACCEPTED, REJECTED, DELAYED, COMPLETED }

enum CaptureMethod { LIVE_CAMERA, GALLERY_UPLOAD }

enum LocationVerificationStatus { VERIFIED, MISMATCH, NO_METADATA, NOT_CHECKED, BROWSER_GPS }

enum AiAnalysisStatus { COMPLETED, FAILED }

enum SeverityLevel { LOW, MEDIUM, HIGH }

enum RepairStatus { PENDING, WORKING, COMPLETED }

enum RepairUpdateKind { STATUS_CHANGE, NOTE, ADMIN_FEEDBACK }

/// Citizen view of repair progress (no engineer identity).
enum RepairProgress { NOT_ASSIGNED, SCHEDULED, IN_PROGRESS, AWAITING_CONFIRMATION, DONE }

T? _optEnum<T extends Enum>(List<T> values, Json json, String key) {
  final value = optString(json, key);
  return value == null ? null : values.byName(value);
}

T _reqEnum<T extends Enum>(List<T> values, Json json, String key) => values.byName(reqString(json, key));

class LatLngValue {
  const LatLngValue(this.latitude, this.longitude);

  final double latitude;
  final double longitude;

  @override
  bool operator ==(Object other) => other is LatLngValue && other.latitude == latitude && other.longitude == longitude;

  @override
  int get hashCode => Object.hash(latitude, longitude);
}

class ReportImage {
  const ReportImage({required this.id, required this.url, required this.width, required this.height});

  final String id;

  /// API path of the protected image (e.g. `/api/v1/reports/:id/images/:imageId`).
  final String url;
  final int width;
  final int height;

  factory ReportImage.fromJson(dynamic value) {
    final json = asJson(value);
    return ReportImage(
      id: reqString(json, 'id'),
      url: reqString(json, 'url'),
      width: reqInt(json, 'width'),
      height: reqInt(json, 'height'),
    );
  }

  static ReportImage? maybe(dynamic value) => value == null ? null : ReportImage.fromJson(value);
}

class DetectionBox {
  const DetectionBox(this.x1, this.y1, this.x2, this.y2);

  final double x1;
  final double y1;
  final double x2;
  final double y2;
}

class Detection {
  const Detection({
    required this.id,
    required this.className,
    required this.confidence,
    required this.box,
    required this.areaFraction,
  });

  final String id;
  final String className;
  final double confidence;
  final DetectionBox box;
  final double areaFraction;

  factory Detection.fromJson(dynamic value) {
    final json = asJson(value);
    final box = reqObject(json, 'box');
    return Detection(
      id: reqString(json, 'id'),
      className: reqString(json, 'className'),
      confidence: reqDouble(json, 'confidence'),
      box: DetectionBox(reqDouble(box, 'x1'), reqDouble(box, 'y1'), reqDouble(box, 'x2'), reqDouble(box, 'y2')),
      areaFraction: reqDouble(json, 'areaFraction'),
    );
  }
}

/// Distinct class names in detection order.
List<String> distinctClasses(List<Detection> detections) {
  final seen = <String>[];
  for (final d in detections) {
    if (!seen.contains(d.className)) seen.add(d.className);
  }
  return seen;
}

// ---------------------------------------------------------------------------
// Citizen views
// ---------------------------------------------------------------------------

class ReportLocation {
  const ReportLocation({
    required this.latitude,
    required this.longitude,
    required this.gpsAccuracyMeters,
    required this.verificationStatus,
    required this.needsReview,
    required this.exifDistanceMeters,
  });

  final double latitude;
  final double longitude;
  final double? gpsAccuracyMeters;
  final LocationVerificationStatus verificationStatus;
  final bool needsReview;
  final double? exifDistanceMeters;

  LatLngValue get point => LatLngValue(latitude, longitude);
}

class ReportAnalysis {
  const ReportAnalysis({
    required this.status,
    required this.analyzedAt,
    required this.model,
    required this.estimatedSeverity,
    required this.severityScore,
    required this.detections,
  });

  final AiAnalysisStatus status;
  final DateTime? analyzedAt;
  final String? model;
  final SeverityLevel? estimatedSeverity;
  final double? severityScore;
  final List<Detection> detections;
}

class Report {
  const Report({
    required this.id,
    required this.status,
    required this.captureMethod,
    required this.description,
    required this.createdAt,
    required this.updatedAt,
    required this.decisionReason,
    required this.repairProgress,
    required this.location,
    required this.analysis,
    required this.image,
  });

  final String id;
  final ReportStatus status;
  final CaptureMethod captureMethod;
  final String? description;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Latest reason while REJECTED or DELAYED.
  final String? decisionReason;
  final RepairProgress? repairProgress;
  final ReportLocation location;
  final ReportAnalysis analysis;
  final ReportImage? image;

  factory Report.fromJson(dynamic value) {
    final json = asJson(value);
    final location = reqObject(json, 'location');
    final analysis = reqObject(json, 'analysis');
    return Report(
      id: reqString(json, 'id'),
      status: _reqEnum(ReportStatus.values, json, 'status'),
      captureMethod: _reqEnum(CaptureMethod.values, json, 'captureMethod'),
      description: optString(json, 'description'),
      createdAt: reqDate(json, 'createdAt'),
      updatedAt: reqDate(json, 'updatedAt'),
      decisionReason: optString(json, 'decisionReason'),
      repairProgress: _optEnum(RepairProgress.values, json, 'repairProgress'),
      location: ReportLocation(
        latitude: reqDouble(location, 'latitude'),
        longitude: reqDouble(location, 'longitude'),
        gpsAccuracyMeters: optDouble(location, 'gpsAccuracyMeters'),
        verificationStatus: _reqEnum(LocationVerificationStatus.values, location, 'verificationStatus'),
        needsReview: reqBool(location, 'needsReview'),
        exifDistanceMeters: optDouble(location, 'exifDistanceMeters'),
      ),
      analysis: ReportAnalysis(
        status: _reqEnum(AiAnalysisStatus.values, analysis, 'status'),
        analyzedAt: optDate(analysis, 'analyzedAt'),
        model: optString(analysis, 'model'),
        estimatedSeverity: _optEnum(SeverityLevel.values, analysis, 'estimatedSeverity'),
        severityScore: optDouble(analysis, 'severityScore'),
        detections: reqList(analysis, 'detections', Detection.fromJson),
      ),
      image: ReportImage.maybe(json['image']),
    );
  }
}

class ReportListItem {
  const ReportListItem({
    required this.id,
    required this.status,
    required this.captureMethod,
    required this.description,
    required this.createdAt,
    required this.repairProgress,
    required this.location,
    required this.verificationStatus,
    required this.needsReview,
    required this.analysisStatus,
    required this.estimatedSeverity,
    required this.detectionCount,
    required this.damageClasses,
    required this.image,
  });

  final String id;
  final ReportStatus status;
  final CaptureMethod captureMethod;
  final String? description;
  final DateTime createdAt;
  final RepairProgress? repairProgress;
  final LatLngValue location;
  final LocationVerificationStatus verificationStatus;
  final bool needsReview;
  final AiAnalysisStatus analysisStatus;
  final SeverityLevel? estimatedSeverity;
  final int detectionCount;
  final List<String> damageClasses;
  final ReportImage? image;

  factory ReportListItem.fromJson(dynamic value) {
    final json = asJson(value);
    final location = reqObject(json, 'location');
    final analysis = reqObject(json, 'analysis');
    return ReportListItem(
      id: reqString(json, 'id'),
      status: _reqEnum(ReportStatus.values, json, 'status'),
      captureMethod: _reqEnum(CaptureMethod.values, json, 'captureMethod'),
      description: optString(json, 'description'),
      createdAt: reqDate(json, 'createdAt'),
      repairProgress: _optEnum(RepairProgress.values, json, 'repairProgress'),
      location: LatLngValue(reqDouble(location, 'latitude'), reqDouble(location, 'longitude')),
      verificationStatus: _reqEnum(LocationVerificationStatus.values, location, 'verificationStatus'),
      needsReview: reqBool(location, 'needsReview'),
      analysisStatus: _reqEnum(AiAnalysisStatus.values, analysis, 'status'),
      estimatedSeverity: _optEnum(SeverityLevel.values, analysis, 'estimatedSeverity'),
      detectionCount: reqInt(analysis, 'detectionCount'),
      damageClasses: stringList(analysis, 'damageClasses'),
      image: ReportImage.maybe(json['image']),
    );
  }
}

class ReportSummary {
  const ReportSummary({required this.total, required this.byStatus});

  final int total;
  final Map<ReportStatus, int> byStatus;

  factory ReportSummary.fromJson(dynamic value) {
    final json = asJson(value);
    return ReportSummary(
      total: reqInt(json, 'total'),
      byStatus: countMap(json, 'byStatus', ReportStatus.values, (s) => s.name),
    );
  }
}

// ---------------------------------------------------------------------------
// Stage 4: shared admin/engineer pieces
// ---------------------------------------------------------------------------

class PersonRef {
  const PersonRef({required this.id, required this.fullName});

  final String id;
  final String fullName;

  factory PersonRef.fromJson(dynamic value) {
    final json = asJson(value);
    return PersonRef(id: reqString(json, 'id'), fullName: reqString(json, 'fullName'));
  }

  static PersonRef? maybe(dynamic value) => value == null ? null : PersonRef.fromJson(value);
}

class RepairPhoto {
  const RepairPhoto({
    required this.image,
    required this.attempt,
    required this.uploadedBy,
    required this.createdAt,
  });

  final ReportImage image;
  final int attempt;
  final PersonRef uploadedBy;
  final DateTime createdAt;

  factory RepairPhoto.fromJson(dynamic value) {
    final json = asJson(value);
    return RepairPhoto(
      image: ReportImage.fromJson(json),
      attempt: reqInt(json, 'attempt'),
      uploadedBy: PersonRef.fromJson(json['uploadedBy']),
      createdAt: reqDate(json, 'createdAt'),
    );
  }
}

class RepairUpdate {
  const RepairUpdate({
    required this.id,
    required this.kind,
    required this.attempt,
    required this.fromStatus,
    required this.toStatus,
    required this.note,
    required this.authorName,
    required this.authorRole,
    required this.createdAt,
  });

  final String id;
  final RepairUpdateKind kind;
  final int attempt;
  final RepairStatus? fromStatus;
  final RepairStatus? toStatus;
  final String? note;
  final String authorName;
  final String authorRole;
  final DateTime createdAt;

  factory RepairUpdate.fromJson(dynamic value) {
    final json = asJson(value);
    final author = reqObject(json, 'author');
    return RepairUpdate(
      id: reqString(json, 'id'),
      kind: _reqEnum(RepairUpdateKind.values, json, 'kind'),
      attempt: reqInt(json, 'attempt'),
      fromStatus: _optEnum(RepairStatus.values, json, 'fromStatus'),
      toStatus: _optEnum(RepairStatus.values, json, 'toStatus'),
      note: optString(json, 'note'),
      authorName: reqString(author, 'fullName'),
      authorRole: reqString(author, 'role'),
      createdAt: reqDate(json, 'createdAt'),
    );
  }
}

class RepairAttempt {
  const RepairAttempt({
    required this.attempt,
    required this.isCurrent,
    required this.engineer,
    required this.photos,
    required this.updates,
  });

  final int attempt;
  final bool isCurrent;
  final PersonRef? engineer;
  final List<RepairPhoto> photos;
  final List<RepairUpdate> updates;

  factory RepairAttempt.fromJson(dynamic value) {
    final json = asJson(value);
    return RepairAttempt(
      attempt: reqInt(json, 'attempt'),
      isCurrent: reqBool(json, 'isCurrent'),
      engineer: PersonRef.maybe(json['engineer']),
      photos: reqList(json, 'photos', RepairPhoto.fromJson),
      updates: reqList(json, 'updates', RepairUpdate.fromJson),
    );
  }
}

class SeverityInfo {
  const SeverityInfo({required this.ai, required this.admin, required this.effective});

  final SeverityLevel? ai;
  final SeverityLevel? admin;
  final SeverityLevel? effective;

  factory SeverityInfo.fromJson(dynamic value) {
    final json = asJson(value);
    return SeverityInfo(
      ai: _optEnum(SeverityLevel.values, json, 'ai'),
      admin: _optEnum(SeverityLevel.values, json, 'admin'),
      effective: _optEnum(SeverityLevel.values, json, 'effective'),
    );
  }
}

T parseEnum<T extends Enum>(List<T> values, String name) => values.byName(name);
T? parseOptEnum<T extends Enum>(List<T> values, Json json, String key) => _optEnum(values, json, key);
T parseReqEnum<T extends Enum>(List<T> values, Json json, String key) => _reqEnum(values, json, key);
