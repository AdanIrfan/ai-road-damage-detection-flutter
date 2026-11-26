/// JSON fixtures shaped exactly like the main backend's responses (see backend/api/src/services/
/// reportViews.ts, adminReport.service.ts, engineerJob.service.ts, analytics.service.ts).
library;

Map<String, dynamic> detectionJson({String id = 'd1', String className = 'pothole', double confidence = 0.69, double areaFraction = 0.044}) => {
      'id': id,
      'className': className,
      'confidence': confidence,
      'box': {'x1': 100.0, 'y1': 200.0, 'x2': 300.0, 'y2': 320.0},
      'areaFraction': areaFraction,
    };

Map<String, dynamic> imageJson({String id = 'img1', String reportId = 'r1'}) => {
      'id': id,
      'url': '/api/v1/reports/$reportId/images/$id',
      'width': 1000,
      'height': 750,
    };

Map<String, dynamic> citizenReportJson({
  String id = '7f3a2c10-0000-4000-8000-000000000001',
  String status = 'SUBMITTED',
  String analysisStatus = 'COMPLETED',
  List<Map<String, dynamic>>? detections,
  String? severity = 'LOW',
  double? score = 0.0304,
  String? decisionReason,
  String? repairProgress,
}) =>
    {
      'id': id,
      'status': status,
      'captureMethod': 'GALLERY_UPLOAD',
      'description': 'Large pothole near the bus stop',
      'createdAt': '2026-11-20T08:00:00.000Z',
      'updatedAt': '2026-11-20T08:00:00.000Z',
      'decisionReason': decisionReason,
      'repairProgress': repairProgress,
      'location': {
        'latitude': 31.5204,
        'longitude': 74.3587,
        'gpsAccuracyMeters': null,
        'verificationStatus': 'VERIFIED',
        'needsReview': false,
        'exifDistanceMeters': 334.2,
      },
      'analysis': {
        'status': analysisStatus,
        'analyzedAt': '2026-11-20T08:00:01.000Z',
        'model': 'best.pt',
        'estimatedSeverity': severity,
        'severityScore': score,
        'detections': detections ?? [detectionJson()],
      },
      'image': imageJson(reportId: id),
    };

Map<String, dynamic> person(String id, String name) => {'id': id, 'fullName': name};

Map<String, dynamic> adminListItemJson({String id = 'r1', String status = 'SUBMITTED', double? distanceMeters}) => {
      'id': id,
      'status': status,
      'captureMethod': 'LIVE_CAMERA',
      'createdAt': '2026-11-20T08:00:00.000Z',
      'description': null,
      'citizen': person('c1', 'Citizen One'),
      'severity': {'ai': 'MEDIUM', 'admin': null, 'effective': 'MEDIUM'},
      'analysis': {'status': 'COMPLETED', 'detectionCount': 1, 'damageClasses': ['pothole']},
      'location': {'verificationStatus': 'BROWSER_GPS', 'needsReview': true, 'latitude': 31.5, 'longitude': 74.3},
      'assignment': {'engineer': null, 'repairStatus': null, 'currentAttempt': null},
      'image': imageJson(reportId: id),
      'distanceMeters': ?distanceMeters,
    };

Map<String, dynamic> attemptJson({int attempt = 1, bool current = true}) => {
      'attempt': attempt,
      'isCurrent': current,
      'engineer': person('e1', 'Engineer One'),
      'photos': [
        {
          'id': 'p1',
          'url': '/api/v1/reports/r1/repair-photos/p1',
          'width': 800,
          'height': 600,
          'attempt': attempt,
          'uploadedBy': person('e1', 'Engineer One'),
          'createdAt': '2026-11-21T09:00:00.000Z',
        },
      ],
      'updates': [
        {
          'id': 'u1',
          'kind': 'STATUS_CHANGE',
          'attempt': attempt,
          'fromStatus': 'PENDING',
          'toStatus': 'WORKING',
          'note': null,
          'author': {'id': 'e1', 'fullName': 'Engineer One', 'role': 'ENGINEER'},
          'createdAt': '2026-11-21T08:00:00.000Z',
        },
        {
          'id': 'u2',
          'kind': 'ADMIN_FEEDBACK',
          'attempt': attempt,
          'fromStatus': null,
          'toStatus': null,
          'note': 'Edges are still broken.',
          'author': {'id': 'a1', 'fullName': 'Admin One', 'role': 'ADMIN'},
          'createdAt': '2026-11-21T10:00:00.000Z',
        },
      ],
    };

Map<String, dynamic> adminReportJson({
  String id = 'r1',
  String status = 'ACCEPTED',
  Map<String, bool>? allowedActions,
  bool assigned = true,
  String analysisStatus = 'COMPLETED',
}) =>
    {
      'id': id,
      'status': status,
      'captureMethod': 'GALLERY_UPLOAD',
      'description': 'Deep pothole',
      'createdAt': '2026-11-20T08:00:00.000Z',
      'updatedAt': '2026-11-21T08:00:00.000Z',
      'citizen': {'id': 'c1', 'fullName': 'Citizen One', 'mobileNumber': '+923001112223', 'status': 'ACTIVE'},
      'location': {
        'latitude': 31.5204,
        'longitude': 74.3587,
        'gpsAccuracyMeters': null,
        'verificationStatus': 'MISMATCH',
        'needsReview': true,
        'exif': {'latitude': 31.6, 'longitude': 74.4, 'distanceMeters': 9500.0},
      },
      'analysis': {
        'status': analysisStatus,
        'errorCode': analysisStatus == 'FAILED' ? 'AI_UNAVAILABLE' : null,
        'analyzedAt': '2026-11-20T08:00:01.000Z',
        'model': 'best.pt',
        'detections': analysisStatus == 'FAILED' ? <Map<String, dynamic>>[] : [detectionJson()],
        'severityScore': analysisStatus == 'FAILED' ? null : 0.0304,
      },
      'severity': {
        'ai': analysisStatus == 'FAILED' ? null : 'LOW',
        'admin': 'HIGH',
        'effective': 'HIGH',
        'adminSetBy': person('a1', 'Admin One'),
        'adminSetAt': '2026-11-20T09:00:00.000Z',
      },
      'image': imageJson(reportId: id),
      'assignment': {
        'status': assigned ? 'ASSIGNED' : 'UNASSIGNED',
        'engineer': assigned
            ? {'id': 'e1', 'fullName': 'Engineer One', 'mobileNumber': '+923004445556', 'status': 'ACTIVE', 'mustChangePassword': false}
            : null,
        'assignedAt': assigned ? '2026-11-20T10:00:00.000Z' : null,
        'repairStatus': assigned ? 'COMPLETED' : null,
        'repairStatusUpdatedAt': assigned ? '2026-11-21T09:30:00.000Z' : null,
        'currentAttempt': assigned ? 1 : null,
      },
      'statusHistory': [
        {'id': 'h1', 'fromStatus': null, 'toStatus': 'SUBMITTED', 'note': null, 'changedBy': {'id': 'c1', 'fullName': 'Citizen One', 'role': 'CITIZEN'}, 'createdAt': '2026-11-20T08:00:00.000Z'},
        {'id': 'h2', 'fromStatus': 'SUBMITTED', 'toStatus': 'UNDER_REVIEW', 'note': null, 'changedBy': {'id': 'a1', 'fullName': 'Admin One', 'role': 'ADMIN'}, 'createdAt': '2026-11-20T08:30:00.000Z'},
        {'id': 'h3', 'fromStatus': 'UNDER_REVIEW', 'toStatus': 'ACCEPTED', 'note': 'Looks valid', 'changedBy': {'id': 'a1', 'fullName': 'Admin One', 'role': 'ADMIN'}, 'createdAt': '2026-11-20T09:00:00.000Z'},
      ],
      'assignmentHistory': assigned
          ? [
              {
                'id': 'as1',
                'attempt': 1,
                'reason': null,
                'engineer': person('e1', 'Engineer One'),
                'previousEngineer': null,
                'assignedBy': person('a1', 'Admin One'),
                'createdAt': '2026-11-20T10:00:00.000Z',
              },
            ]
          : <Map<String, dynamic>>[],
      'repairAttempts': assigned ? [attemptJson()] : <Map<String, dynamic>>[],
      'allowedActions': allowedActions ??
          {'review': false, 'decide': false, 'assign': true, 'feedback': true, 'confirmCompletion': true, 'retryAnalysis': false},
    };

Map<String, dynamic> engineerJobJson({String status = 'ACCEPTED', String repairStatus = 'WORKING', int photos = 0, List<String>? transitions, String? feedback}) => {
      'id': 'r1',
      'status': status,
      'description': 'Deep pothole',
      'createdAt': '2026-11-20T08:00:00.000Z',
      'assignedAt': '2026-11-20T10:00:00.000Z',
      'location': {'latitude': 31.5204, 'longitude': 74.3587, 'gpsAccuracyMeters': 12.0},
      'severity': {'ai': 'LOW', 'admin': null, 'effective': 'LOW'},
      'analysis': {'status': 'COMPLETED', 'detections': [detectionJson()]},
      'image': imageJson(),
      'repair': {
        'status': repairStatus,
        'statusUpdatedAt': '2026-11-21T08:00:00.000Z',
        'currentAttempt': 1,
        'currentAttemptPhotoCount': photos,
        'maxPhotosPerAttempt': 5,
        'canUploadPhotos': repairStatus != 'COMPLETED',
        'allowedTransitions': transitions ?? (repairStatus == 'WORKING' ? ['COMPLETED'] : repairStatus == 'PENDING' ? ['WORKING'] : ['WORKING']),
        'latestFeedback': feedback == null ? null : {'note': feedback, 'createdAt': '2026-11-21T10:00:00.000Z'},
      },
      'attempts': [attemptJson()],
    };

Map<String, dynamic> analyticsJson() => {
      'range': {'from': '2026-10-28', 'to': '2026-11-26', 'granularity': 'day'},
      'total': 3,
      'overTime': [
        {'period': '2026-11-20', 'count': 2},
        {'period': '2026-11-21', 'count': 1},
      ],
      'byStatus': {'SUBMITTED': 1, 'UNDER_REVIEW': 0, 'ACCEPTED': 1, 'REJECTED': 0, 'DELAYED': 0, 'COMPLETED': 1},
      'bySeverity': {'HIGH': 1, 'MEDIUM': 0, 'LOW': 1, 'NONE': 1},
      'damageClasses': {
        'byClass': [
          {'className': 'pothole', 'reports': 2},
        ],
        'noDetections': 1,
        'aiFailed': 0,
      },
      'repairProgress': {'unassigned': 0, 'pending': 0, 'working': 1, 'awaitingConfirmation': 0, 'completed': 1},
      'engineerWorkload': [
        {'engineerId': 'e1', 'fullName': 'Engineer One', 'status': 'ACTIVE', 'open': 1, 'awaitingConfirmation': 0, 'completed': 1},
      ],
      'location': {
        'byStatus': [
          {'status': 'VERIFIED', 'reports': 1, 'needsReview': 0},
          {'status': 'BROWSER_GPS', 'reports': 2, 'needsReview': 1},
        ],
        'needsReview': 1,
      },
      'turnaround': {
        'toReview': {'reports': 2, 'medianHours': 0.5, 'averageHours': 0.75},
        'toDecision': {'reports': 2, 'medianHours': 1.0, 'averageHours': 1.2},
        'toCompletion': {'reports': 1, 'medianHours': null, 'averageHours': null},
      },
    };

Map<String, dynamic> notificationJson({String id = 'n1', String type = 'REPORT_ACCEPTED', String? reportId = 'r1', String? conversationId, String? chatWithUserId, bool read = false}) => {
      'id': id,
      'type': type,
      'title': 'Report accepted',
      'body': 'Your report was accepted.',
      'reportId': reportId,
      'conversationId': conversationId,
      'chatWithUserId': chatWithUserId,
      'readAt': read ? '2026-11-22T10:00:00.000Z' : null,
      'createdAt': '2026-11-22T09:00:00.000Z',
    };
