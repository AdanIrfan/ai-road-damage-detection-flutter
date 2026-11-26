import 'json.dart';

/// Mirrors backend/api/src/services/inAppNotification.service.ts.
enum NotificationType {
  REPORT_SUBMITTED,
  REPORT_ACCEPTED,
  REPORT_REJECTED,
  REPORT_DELAYED,
  REPAIR_STARTED,
  REPAIR_UPDATED,
  REPAIR_CONFIRMED,
  NEW_REPORT,
  AI_ANALYSIS_FAILED,
  REPAIR_AWAITING_CONFIRMATION,
  JOB_ASSIGNED,
  JOB_REASSIGNED,
  REWORK_REQUESTED,
  CHAT_MESSAGE,
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.reportId,
    required this.conversationId,
    required this.chatWithUserId,
    required this.readAt,
    required this.createdAt,
  });

  final String id;

  /// Null for a type this app version does not know yet (still listed, generic icon).
  final NotificationType? type;
  final String title;
  final String body;
  final String? reportId;
  final String? conversationId;
  final String? chatWithUserId;
  final DateTime? readAt;
  final DateTime createdAt;

  bool get unread => readAt == null;

  factory AppNotification.fromJson(dynamic value) {
    final json = asJson(value);
    final type = reqString(json, 'type');
    return AppNotification(
      id: reqString(json, 'id'),
      type: NotificationType.values.where((t) => t.name == type).firstOrNull,
      title: reqString(json, 'title'),
      body: reqString(json, 'body'),
      reportId: optString(json, 'reportId'),
      conversationId: optString(json, 'conversationId'),
      chatWithUserId: optString(json, 'chatWithUserId'),
      readAt: optDate(json, 'readAt'),
      createdAt: reqDate(json, 'createdAt'),
    );
  }

  AppNotification markedRead(DateTime at) => AppNotification(
        id: id,
        type: type,
        title: title,
        body: body,
        reportId: reportId,
        conversationId: conversationId,
        chatWithUserId: chatWithUserId,
        readAt: readAt ?? at,
        createdAt: createdAt,
      );
}

class NotificationPage {
  const NotificationPage({
    required this.items,
    required this.page,
    required this.pageSize,
    required this.total,
    required this.unread,
  });

  final List<AppNotification> items;
  final int page;
  final int pageSize;
  final int total;
  final int unread;

  factory NotificationPage.fromJson(dynamic value) {
    final json = asJson(value);
    return NotificationPage(
      items: reqList(json, 'items', AppNotification.fromJson),
      page: reqInt(json, 'page'),
      pageSize: reqInt(json, 'pageSize'),
      total: reqInt(json, 'total'),
      unread: reqInt(json, 'unread'),
    );
  }

  NotificationPage copyWith({List<AppNotification>? items, int? unread}) =>
      NotificationPage(items: items ?? this.items, page: page, pageSize: pageSize, total: total, unread: unread ?? this.unread);
}
