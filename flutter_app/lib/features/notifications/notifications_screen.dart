import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/widgets/ui.dart';
import 'notification_widgets.dart';

/// The full notification list for any role (the phone view, and "View all" on desktop).
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  final _listKey = GlobalKey<NotificationListState>();
  int? _unread;
  bool _marking = false;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    return ContentWidth(
      maxWidth: 672,
      child: Gap(
        children: [
          PageHeader(
            title: 'Notifications',
            description: _unread == null ? null : (_unread == 0 ? 'You are up to date.' : '$_unread unread'),
            actions: [
              AppButton(
                label: 'Mark all as read',
                variant: ButtonVariant.secondary,
                loading: _marking,
                onPressed: _unread == null || _unread == 0
                    ? null
                    : () async {
                        setState(() => _marking = true);
                        await _listKey.currentState?.markAllRead();
                        if (mounted) setState(() => _marking = false);
                      },
              ),
            ],
          ),
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: c.surface,
              border: Border.all(color: c.border),
              borderRadius: BorderRadius.circular(12),
            ),
            child: NotificationList(key: _listKey, ref: ref, pageSize: 20, onLoaded: (page) => setState(() => _unread = page.unread)),
          ),
        ],
      ),
    );
  }
}
