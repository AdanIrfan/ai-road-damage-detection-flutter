import 'json.dart';
import 'user.dart';

/// Mirrors the backend's chat views (src/services/chat.service.ts).

/// Same limit as the backend (CHAT_MESSAGE_MAX_LENGTH).
const chatMessageMaxLength = 2000;

class ChatContact {
  const ChatContact({required this.id, required this.fullName, required this.role, required this.status});

  final String id;
  final String fullName;
  final UserRole role;
  final AccountStatus status;

  factory ChatContact.fromJson(dynamic value) {
    final json = asJson(value);
    return ChatContact(
      id: reqString(json, 'id'),
      fullName: reqString(json, 'fullName'),
      role: UserRole.values.byName(reqString(json, 'role')),
      status: AccountStatus.values.byName(reqString(json, 'status')),
    );
  }
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.clientId,
    required this.body,
    required this.createdAt,
  });

  final String id;
  final String conversationId;
  final String senderId;
  final String clientId;
  final String body;

  /// Kept as the server's ISO string too, for stable ordering identical to the React app.
  final String createdAt;

  DateTime get createdAtDate => DateTime.parse(createdAt);

  factory ChatMessage.fromJson(dynamic value) {
    final json = asJson(value);
    return ChatMessage(
      id: reqString(json, 'id'),
      conversationId: reqString(json, 'conversationId'),
      senderId: reqString(json, 'senderId'),
      clientId: reqString(json, 'clientId'),
      body: reqString(json, 'body'),
      createdAt: reqString(json, 'createdAt'),
    );
  }
}

class Conversation {
  const Conversation({
    required this.id,
    required this.contact,
    required this.lastMessageAt,
    required this.lastMessage,
    required this.createdAt,
  });

  final String id;
  final ChatContact contact;
  final String? lastMessageAt;
  final ChatMessage? lastMessage;
  final String createdAt;

  factory Conversation.fromJson(dynamic value) {
    final json = asJson(value);
    return Conversation(
      id: reqString(json, 'id'),
      contact: ChatContact.fromJson(json['contact']),
      lastMessageAt: optString(json, 'lastMessageAt'),
      lastMessage: json['lastMessage'] == null ? null : ChatMessage.fromJson(json['lastMessage']),
      createdAt: reqString(json, 'createdAt'),
    );
  }

  Conversation withLastMessage(ChatMessage message) =>
      Conversation(id: id, contact: contact, lastMessageAt: message.createdAt, lastMessage: message, createdAt: createdAt);
}

class MessagePage {
  const MessagePage({required this.messages, required this.hasMore});

  final List<ChatMessage> messages;
  final bool hasMore;

  factory MessagePage.fromJson(dynamic value) {
    final json = asJson(value);
    return MessagePage(messages: reqList(json, 'messages', ChatMessage.fromJson), hasMore: reqBool(json, 'hasMore'));
  }
}

/// Oldest first, no duplicates (a message can arrive by push and by REST catch-up).
List<ChatMessage> mergeMessages(List<ChatMessage> current, List<ChatMessage> incoming) {
  final byId = <String, ChatMessage>{for (final m in current) m.id: m};
  for (final m in incoming) {
    byId[m.id] = m;
  }
  final list = byId.values.toList()
    ..sort((a, b) {
      final byTime = a.createdAt.compareTo(b.createdAt);
      return byTime != 0 ? byTime : a.id.compareTo(b.id);
    });
  return list;
}
