import '../../core/api/api_client.dart';
import '../models/chat.dart';
import '../models/json.dart';

/// REST part of chat: contacts, conversations and history. Messages are sent over the WebSocket.
class ChatApi {
  ChatApi(this._api);

  final ApiClient _api;

  Future<List<ChatContact>> contacts() =>
      _api.get('/api/v1/chat/contacts', (d) => reqList(asJson(d), 'contacts', ChatContact.fromJson));

  Future<List<Conversation>> conversations() =>
      _api.get('/api/v1/chat/conversations', (d) => reqList(asJson(d), 'conversations', Conversation.fromJson));

  Future<Conversation> open(String userId) =>
      _api.post('/api/v1/chat/conversations', (d) => Conversation.fromJson(asJson(d)['conversation']), {'userId': userId});

  Future<MessagePage> messages(String conversationId, {String? after, String? before, int limit = 50}) {
    final query = <String, String>{'limit': '$limit', 'after': ?after, 'before': ?before};
    return _api.get(
      Uri(path: '/api/v1/chat/conversations/${Uri.encodeComponent(conversationId)}/messages', queryParameters: query).toString(),
      MessagePage.fromJson,
    );
  }
}
