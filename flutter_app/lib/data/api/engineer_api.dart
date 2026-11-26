import 'package:dio/dio.dart';

import '../../core/api/api_client.dart';
import '../models/engineer.dart';
import '../models/json.dart';
import '../models/report.dart';
import '../models/user.dart';
import 'photo_upload.dart';

/// Engineer job endpoints (/api/v1/engineer). Only the engineer's own jobs are returned.
/// Every action sends the attempt number shown on screen, so a stale action fails (409) instead
/// of touching another attempt.
class EngineerApi {
  EngineerApi(this._api);

  final ApiClient _api;

  static String _base(String id) => '/api/v1/engineer/jobs/${Uri.encodeComponent(id)}';
  static EngineerJob _job(dynamic d) => EngineerJob.fromJson(asJson(d)['job']);

  Future<EngineerSummary> summary() =>
      _api.get('/api/v1/engineer/summary', (d) => EngineerSummary.fromJson(asJson(d)['summary']));

  Future<Paginated<EngineerJobListItem>> list(String scope, int page, {int pageSize = 20}) => _api.get(
        '/api/v1/engineer/jobs?scope=$scope&page=$page&pageSize=$pageSize',
        (d) => Paginated.fromJson(d, EngineerJobListItem.fromJson),
      );

  Future<EngineerJob> get(String id) => _api.get(_base(id), _job);

  Future<EngineerJob> setRepairStatus(String id, RepairStatus status, int expectedAttempt, [String? note]) => _api.patch(
        '${_base(id)}/repair-status',
        _job,
        {'status': status.name, 'expectedAttempt': expectedAttempt, if (note != null && note.isNotEmpty) 'note': note},
      );

  Future<EngineerJob> addNote(String id, String note, int expectedAttempt) =>
      _api.post('${_base(id)}/notes', _job, {'note': note, 'expectedAttempt': expectedAttempt});

  Future<int> addPhoto(String id, PhotoUpload photo, int expectedAttempt) => _api.postForm(
        '${_base(id)}/photos',
        (d) => reqInt(asJson(d), 'currentAttemptPhotoCount'),
        () => FormData()
          ..fields.add(MapEntry('expectedAttempt', '$expectedAttempt'))
          ..files.add(MapEntry('image', photo.toMultipart('repair'))),
      );
}
