import 'package:dio/dio.dart';

import '../../core/api/api_client.dart';
import '../models/json.dart';
import '../models/report.dart';
import '../models/user.dart';
import 'photo_upload.dart';

const descriptionMaxLength = 1000;

/// Used only to warn the citizen before submitting. The backend decides with its own configurable
/// GPS_ACCURACY_THRESHOLD_METERS (default 100 m) and flags such reports; it never rejects them.
const gpsAccuracyWarningMeters = 100;

/// What the "new report" flow hands to the submit call.
class ReportDraft {
  const ReportDraft({
    required this.captureMethod,
    required this.photo,
    required this.location,
    this.gpsAccuracyMeters,
    this.description = '',
  });

  final CaptureMethod captureMethod;
  final PhotoUpload photo;
  final LatLngValue location;

  /// Live camera only.
  final double? gpsAccuracyMeters;
  final String description;
}

/// Citizen report endpoints (/api/v1/reports). The backend returns only the citizen's own reports.
class ReportsApi {
  ReportsApi(this._api);

  final ApiClient _api;

  Future<Paginated<ReportListItem>> list({required int page, required int pageSize, ReportStatus? status, String? sort}) {
    final query = <String, String>{'page': '$page', 'pageSize': '$pageSize'};
    if (status != null) query['status'] = status.name;
    if (sort != null) query['sort'] = sort;
    return _api.get(Uri(path: '/api/v1/reports', queryParameters: query).toString(), (d) => Paginated.fromJson(d, ReportListItem.fromJson));
  }

  Future<ReportSummary> summary() => _api.get('/api/v1/reports/summary', (d) => ReportSummary.fromJson(asJson(d)['summary']));

  Future<Report> get(String id) => _api.get('/api/v1/reports/${Uri.encodeComponent(id)}', (d) => Report.fromJson(asJson(d)['report']));

  Future<Report> submit(ReportDraft draft) => _api.postForm(
        '/api/v1/reports',
        (d) => Report.fromJson(asJson(d)['report']),
        () {
          final form = FormData();
          form.fields
            ..add(MapEntry('captureMethod', draft.captureMethod.name))
            // Fixed precision keeps the fields short; 6 decimals is about 0.1 m.
            ..add(MapEntry('latitude', draft.location.latitude.toStringAsFixed(6)))
            ..add(MapEntry('longitude', draft.location.longitude.toStringAsFixed(6)));
          if (draft.gpsAccuracyMeters != null) {
            form.fields.add(MapEntry('gpsAccuracyMeters', draft.gpsAccuracyMeters!.toStringAsFixed(1)));
          }
          if (draft.description.trim().isNotEmpty) {
            form.fields.add(MapEntry('description', draft.description.trim()));
          }
          form.files.add(MapEntry('image', draft.photo.toMultipart('photo')));
          return form;
        },
      );
}
