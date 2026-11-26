import '../../core/api/api_client.dart';
import '../models/json.dart';
import '../models/notification.dart';

/// In-app notifications (/api/v1/notifications), own rows only.
class NotificationsApi {
  NotificationsApi(this._api);

  final ApiClient _api;

  static int _unread(dynamic d) => reqInt(asJson(d), 'unread');

  Future<NotificationPage> list({int page = 1, int pageSize = 20}) =>
      _api.get('/api/v1/notifications?page=$page&pageSize=$pageSize', NotificationPage.fromJson);

  Future<int> unreadCount() => _api.get('/api/v1/notifications/unread-count', _unread);

  Future<int> markRead(String id) => _api.post('/api/v1/notifications/${Uri.encodeComponent(id)}/read', _unread);

  Future<int> markAllRead() => _api.post('/api/v1/notifications/read-all', _unread);

  Future<int> markConversationRead(String conversationId) =>
      _api.post('/api/v1/notifications/conversations/${Uri.encodeComponent(conversationId)}/read', _unread);
}
