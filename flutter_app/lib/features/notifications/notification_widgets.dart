import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_error.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/format/labels.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../data/models/notification.dart';
import '../../data/models/user.dart';
import '../../shared/widgets/ui.dart';
import 'notifications_controller.dart';

IconData notificationIcon(NotificationType? type) => switch (type) {
  NotificationType.REPORT_SUBMITTED || NotificationType.NEW_REPORT => LucideIcons.fileText,
  NotificationType.REPORT_ACCEPTED || NotificationType.REPAIR_CONFIRMED || NotificationType.REPAIR_AWAITING_CONFIRMATION => LucideIcons.circleCheck,
  NotificationType.REPORT_REJECTED => LucideIcons.circleX,
  NotificationType.REPORT_DELAYED => LucideIcons.clock,
  NotificationType.REPAIR_STARTED || NotificationType.REPAIR_UPDATED => LucideIcons.wrench,
  NotificationType.AI_ANALYSIS_FAILED => LucideIcons.triangleAlert,
  NotificationType.JOB_ASSIGNED => LucideIcons.briefcase,
  NotificationType.JOB_REASSIGNED => LucideIcons.repeat,
  NotificationType.REWORK_REQUESTED => LucideIcons.rotateCcw,
  NotificationType.CHAT_MESSAGE => LucideIcons.messageSquare,
  null => LucideIcons.bell,
};

/// Where a notification leads for this role, or null when there is nothing to open.
String? notificationHref(AppNotification n, UserRole role) {
  if (n.conversationId != null) {
    return n.chatWithUserId == null ? '/chat' : '/chat?with=${Uri.encodeComponent(n.chatWithUserId!)}';
  }
  if (n.reportId != null) {
    final id = Uri.encodeComponent(n.reportId!);
    return switch (role) {
      UserRole.ADMIN => '/admin/reports/$id',
      UserRole.ENGINEER => '/engineer/jobs/$id',
      UserRole.CITIZEN => '/reports/$id',
    };
  }
  return null;
}

/// One notification row. Unread rows have a dot, a bold title and a tinted background (never
/// colour alone).
class NotificationItem extends StatelessWidget {
  const NotificationItem({super.key, required this.notification, required this.onOpen, this.dense = false});

  final AppNotification notification;
  final VoidCallback onOpen;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    final n = notification;
    final reference = n.reportId != null ? reportRef(n.reportId!) : (n.conversationId != null ? 'Messages' : null);
    return Semantics(
      button: true,
      label: '${n.title}${n.unread ? ', unread' : ''}. ${n.body}',
      excludeSemantics: true,
      child: Material(
        color: n.unread ? c.accentSoft : c.surface,
        child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: dense ? 12 : 16, vertical: dense ? 12 : 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: n.unread ? c.accent : Colors.transparent),
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(color: c.surfaceMuted, borderRadius: BorderRadius.circular(Radii.md)),
                  child: Icon(notificationIcon(n.type), size: 18, color: c.text),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        n.title,
                        style: TextStyle(fontSize: 14, fontWeight: n.unread ? FontWeight.w700 : FontWeight.w500, color: c.text),
                      ),
                      Text(n.body, style: TextStyle(fontSize: 13, color: c.textSecondary)),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          if (reference != null) ...[Text(reference, style: monoStyle(context)), const SizedBox(width: 8)],
                          Text(relativeTime(n.createdAt), style: TextStyle(fontSize: 12, color: c.textMuted)),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Loads one page of notifications and keeps it in step with read actions and the unread badge.
class NotificationList extends StatefulWidget {
  const NotificationList({
    super.key,
    required this.ref,
    required this.pageSize,
    this.dense = false,
    this.onNavigate,
    this.showPagination = true,
    this.onLoaded,
  });

  final WidgetRef ref;
  final int pageSize;
  final bool dense;

  /// Called after a row navigated somewhere (the dropdown closes itself).
  final VoidCallback? onNavigate;
  final bool showPagination;
  final ValueChanged<NotificationPage>? onLoaded;

  @override
  State<NotificationList> createState() => NotificationListState();
}

class NotificationListState extends State<NotificationList> {
  int _page = 1;
  NotificationPage? _data;
  bool _loading = true;
  String? _error;
  ProviderSubscription<int>? _unreadSub;

  @override
  void initState() {
    super.initState();
    _load();
    // Reload whenever the polled unread count changes (something new arrived).
    _unreadSub = widget.ref.listenManual(unreadNotificationsProvider, (previous, next) {
      if (previous != next && _data != null && next != _data!.unread) _load();
    });
  }

  @override
  void dispose() {
    _unreadSub?.close();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await widget.ref.read(notificationsApiProvider).list(page: _page, pageSize: widget.pageSize);
      if (!mounted) return;
      setState(() => _data = result);
      widget.ref.read(unreadNotificationsProvider.notifier).set(result.unread);
      widget.onLoaded?.call(result);
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _open(AppNotification n) {
    if (n.unread) {
      final now = DateTime.now();
      setState(() {
        _data = _data?.copyWith(items: [for (final x in _data!.items) x.id == n.id ? x.markedRead(now) : x]);
      });
      widget.ref
          .read(notificationsApiProvider)
          .markRead(n.id)
          .then((count) => widget.ref.read(unreadNotificationsProvider.notifier).set(count), onError: (Object _) {});
    }
    final role = widget.ref.read(currentUserProvider).role;
    final href = notificationHref(n, role);
    if (href != null) {
      widget.onNavigate?.call();
      context.go(href);
    }
  }

  /// Marks everything read; exposed for the page header and dropdown header.
  Future<void> markAllRead() async {
    try {
      final count = await widget.ref.read(notificationsApiProvider).markAllRead();
      final now = DateTime.now();
      if (!mounted) return;
      setState(() => _data = _data?.copyWith(unread: 0, items: [for (final x in _data!.items) x.markedRead(now)]));
      widget.ref.read(unreadNotificationsProvider.notifier).set(count);
      if (_data != null) widget.onLoaded?.call(_data!);
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    if (_error != null && _data == null) {
      return Padding(padding: const EdgeInsets.all(16), child: AppAlert(_error!));
    }
    if (_data == null) {
      return const Padding(padding: EdgeInsets.all(16), child: SkeletonList(rows: 4));
    }
    if (_data!.items.isEmpty) {
      return const EmptyState(
        icon: LucideIcons.bellOff,
        title: 'No notifications yet',
        description: 'Updates about your reports, jobs and messages will appear here.',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_error != null) Padding(padding: const EdgeInsets.all(12), child: AppAlert(_error!)),
        Opacity(
          opacity: _loading ? 0.6 : 1,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < _data!.items.length; i++) ...[
                if (i > 0) Divider(height: 1, color: c.border),
                NotificationItem(notification: _data!.items[i], dense: widget.dense, onOpen: () => _open(_data!.items[i])),
              ],
            ],
          ),
        ),
        if (widget.showPagination && _data!.total > widget.pageSize)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: PaginationBar(
              page: _data!.page,
              pageSize: _data!.pageSize,
              total: _data!.total,
              noun: 'notification',
              loading: _loading,
              onPage: (p) {
                _page = p;
                _load();
              },
            ),
          ),
      ],
    );
  }
}

/// The badge on the bell.
class BellIcon extends StatelessWidget {
  const BellIcon({super.key, required this.unread, required this.onDark});

  final int unread;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Icon(LucideIcons.bell, size: 20, color: onDark ? Palette.white : c.text),
        if (unread > 0)
          Positioned(
            right: -8,
            top: -7,
            child: Container(
              constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: onDark ? Palette.road400 : c.accent,
                borderRadius: BorderRadius.circular(Radii.pill),
                border: onDark ? null : Border.all(color: c.surface, width: 2),
              ),
              child: Text(
                unread > 99 ? '99+' : '$unread',
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: onDark ? Palette.ink900 : Palette.white),
              ),
            ),
          ),
      ],
    );
  }
}

/// Desktop: the bell opens a dropdown with the latest notifications.
class NotificationBellDropdown extends ConsumerStatefulWidget {
  const NotificationBellDropdown({super.key});

  @override
  ConsumerState<NotificationBellDropdown> createState() => _NotificationBellDropdownState();
}

class _NotificationBellDropdownState extends ConsumerState<NotificationBellDropdown> {
  final _portal = OverlayPortalController();
  final _link = LayerLink();
  final _listKey = GlobalKey<NotificationListState>();
  int _unreadInList = 0;

  void _toggle() => setState(_portal.toggle);

  void _close() {
    if (_portal.isShowing) setState(_portal.hide);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    final unread = ref.watch(unreadNotificationsProvider);
    return CompositedTransformTarget(
      link: _link,
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (context) => Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(onTap: _close, behavior: HitTestBehavior.translucent),
            ),
            CompositedTransformFollower(
              link: _link,
              targetAnchor: Alignment.bottomRight,
              followerAnchor: Alignment.topRight,
              offset: const Offset(0, 8),
              child: Align(
                alignment: Alignment.topRight,
                child: CallbackShortcuts(
                  bindings: {const SingleActivator(LogicalKeyboardKey.escape): _close},
                  child: Focus(
                    autofocus: true,
                    child: Material(
                      color: c.surface,
                      elevation: 8,
                      shadowColor: const Color(0x240E1A2B),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(Radii.lg),
                        side: BorderSide(color: c.border),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: 416, maxHeight: (MediaQuery.sizeOf(context).height - 80).clamp(200, 544)),
                        child: SizedBox(
                          width: 416,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text.rich(
                                        TextSpan(
                                          text: 'Notifications',
                                          children: [
                                            if (unread > 0)
                                              TextSpan(
                                                text: ' · $unread unread',
                                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: c.textMuted),
                                              ),
                                          ],
                                        ),
                                        style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: unread == 0 && _unreadInList == 0 ? null : () => _listKey.currentState?.markAllRead(),
                                      child: const Text('Mark all as read'),
                                    ),
                                  ],
                                ),
                              ),
                              Divider(height: 1, color: c.border),
                              Flexible(
                                child: SingleChildScrollView(
                                  child: NotificationList(
                                    key: _listKey,
                                    ref: ref,
                                    pageSize: 8,
                                    dense: true,
                                    showPagination: false,
                                    onNavigate: _close,
                                    onLoaded: (page) => setState(() => _unreadInList = page.unread),
                                  ),
                                ),
                              ),
                              Divider(height: 1, color: c.border),
                              InkWell(
                                onTap: () {
                                  _close();
                                  context.go('/notifications');
                                },
                                child: Container(
                                  height: 44,
                                  alignment: Alignment.center,
                                  child: Text(
                                    'View all notifications',
                                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.accentText),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        child: Semantics(
          button: true,
          label: unread == 0 ? 'Notifications' : 'Notifications, $unread unread',
          expanded: _portal.isShowing,
          excludeSemantics: true,
          child: Material(
            color: _portal.isShowing ? c.accentSoft : c.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(Radii.sm),
              side: BorderSide(color: _portal.isShowing ? c.accent : c.border),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(Radii.sm),
              onTap: _toggle,
              child: SizedBox(
                width: 40,
                height: 40,
                child: Center(child: BellIcon(unread: unread, onDark: false)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
