import '../../core/api/api_client.dart';
import '../models/admin.dart';
import '../models/analytics.dart';
import '../models/json.dart';
import '../models/report.dart';
import '../models/user.dart';

/// Filter keys of GET /admin/reports, kept as strings so they map 1:1 to the URL query.
const adminReportFilterKeys = [
  'page',
  'sort',
  'search',
  'status',
  'severity',
  'from',
  'to',
  'captureMethod',
  'needsLocationReview',
  'aiStatus',
  'assignment',
  'engineerId',
  'repairStatus',
];

/// Admin endpoints: reports, workflow actions, assignment, engineers, analytics, system status.
class AdminApi {
  AdminApi(this._api);

  final ApiClient _api;

  static String _base(String id) => '/api/v1/admin/reports/${Uri.encodeComponent(id)}';

  static String _withQuery(String path, Map<String, String> query) {
    final clean = {for (final e in query.entries) if (e.value.isNotEmpty) e.key: e.value};
    return clean.isEmpty ? path : Uri(path: path, queryParameters: clean).toString();
  }

  Future<AdminDashboard> dashboard() =>
      _api.get('/api/v1/admin/dashboard', (d) => AdminDashboard.fromJson(asJson(d)['dashboard']));

  Future<Paginated<AdminReportListItem>> list(Map<String, String> filters) =>
      _api.get(_withQuery('/api/v1/admin/reports', filters), (d) => Paginated.fromJson(d, AdminReportListItem.fromJson));

  /// Points for the overview map: same filters as the list, newest first, capped by the backend.
  Future<MapPointsResult> map(Map<String, String> filters) {
    final query = Map<String, String>.from(filters)
      ..remove('page')
      ..remove('pageSize');
    return _api.get(_withQuery('/api/v1/admin/reports/map', query), MapPointsResult.fromJson);
  }

  Future<AdminReport> get(String id) => _api.get(_base(id), (d) => AdminReport.fromJson(asJson(d)['report']));

  Future<PossibleDuplicates> possibleDuplicates(String id) =>
      _api.get('${_base(id)}/possible-duplicates', PossibleDuplicates.fromJson);

  /// Runs the automatic analysis again for a report whose analysis failed.
  /// Returns the report and "completed" or "failed".
  Future<(AdminReport, String)> retryAnalysis(String id) => _api.post('${_base(id)}/retry-analysis', (d) {
        final json = asJson(d);
        return (AdminReport.fromJson(json['report']), reqString(json, 'analysis'));
      });

  Future<AdminActionResult> review(String id) => _api.post('${_base(id)}/review', AdminActionResult.fromJson);

  Future<AdminActionResult> decide(String id, String decision, [String? reason]) => _api.post(
        '${_base(id)}/decision',
        AdminActionResult.fromJson,
        reason == null || reason.isEmpty ? {'decision': decision} : {'decision': decision, 'reason': reason},
      );

  Future<AdminActionResult> setSeverity(String id, SeverityLevel severity) =>
      _api.patch('${_base(id)}/severity', AdminActionResult.fromJson, {'severity': severity.name});

  Future<List<EngineerSuggestion>> suggestions(String id) => _api.get(
        '${_base(id)}/engineer-suggestions',
        (d) => reqList(asJson(d), 'engineers', EngineerSuggestion.fromJson),
      );

  Future<AdminActionResult> assign(String id, String engineerId, [String? reason]) => _api.post(
        '${_base(id)}/assignment',
        AdminActionResult.fromJson,
        reason == null || reason.isEmpty ? {'engineerId': engineerId} : {'engineerId': engineerId, 'reason': reason},
      );

  Future<AdminActionResult> feedback(String id, String note, int expectedAttempt) =>
      _api.post('${_base(id)}/feedback', AdminActionResult.fromJson, {'note': note, 'expectedAttempt': expectedAttempt});

  Future<AdminActionResult> confirmCompletion(String id, int expectedAttempt, [String? note]) => _api.post(
        '${_base(id)}/confirm-completion',
        AdminActionResult.fromJson,
        note == null || note.isEmpty ? {'expectedAttempt': expectedAttempt} : {'expectedAttempt': expectedAttempt, 'note': note},
      );

  // --- Engineers -------------------------------------------------------------

  Future<Paginated<EngineerAccount>> engineers({required int page, required int pageSize, String? search, AccountStatus? status}) {
    final query = <String, String>{'page': '$page', 'pageSize': '$pageSize'};
    if (search != null && search.isNotEmpty) query['search'] = search;
    if (status != null) query['status'] = status.name;
    return _api.get(_withQuery('/api/v1/admin/engineers', query), (d) => Paginated.fromJson(d, EngineerAccount.fromJson));
  }

  Future<EngineerAccount> engineer(String id) => _api.get(
        '/api/v1/admin/engineers/${Uri.encodeComponent(id)}',
        (d) => EngineerAccount.fromJson(asJson(d)['engineer']),
      );

  Future<User> createEngineer({required String fullName, required String mobileNumber, required String temporaryPassword}) =>
      _api.post('/api/v1/admin/engineers', (d) => User.fromJson(asJson(d)['engineer']), {
        'fullName': fullName,
        'mobileNumber': mobileNumber,
        'temporaryPassword': temporaryPassword,
      });

  Future<User> updateEngineer(String id, {String? fullName, String? mobileNumber}) => _api.patch(
        '/api/v1/admin/engineers/${Uri.encodeComponent(id)}',
        (d) => User.fromJson(asJson(d)['engineer']),
        {'fullName': ?fullName, 'mobileNumber': ?mobileNumber},
      );

  Future<User> setEngineerStatus(String id, AccountStatus status) => _api.patch(
        '/api/v1/admin/engineers/${Uri.encodeComponent(id)}/status',
        (d) => User.fromJson(asJson(d)['engineer']),
        {'status': status.name},
      );

  // --- Analytics and system status ------------------------------------------

  Future<AdminAnalytics> analytics({String? from, String? to, AnalyticsGranularity? granularity}) => _api.get(
        _withQuery('/api/v1/admin/analytics', {'from': from ?? '', 'to': to ?? '', 'granularity': granularity?.name ?? ''}),
        (d) => AdminAnalytics.fromJson(asJson(d)['analytics']),
      );

  Future<AiHealth> systemStatus() => _api.get('/api/v1/admin/system-status', (d) => AiHealth.fromJson(asJson(d)['ai']));
}
