import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/providers.dart';

/// Keeps the unread count current: asks every 30 seconds while the app is in the foreground, and
/// again whenever it comes back to the foreground. Polling (not a socket) is deliberate and the
/// same as the React app: it works for all three roles and needs no extra infrastructure. A failed
/// poll is ignored; the next one simply tries again.
class UnreadNotifications extends Notifier<int> {
  static const pollInterval = Duration(seconds: 30);
  Timer? _timer;
  AppLifecycleListener? _lifecycle;
  bool _foreground = true;

  @override
  int build() {
    final signedIn = ref.watch(authControllerProvider.select((s) => s is Authenticated ? s.user.id : null));
    // Riverpod runs onDispose before every rebuild (e.g. login/logout), so this is the only
    // place the timer and listener are released.
    ref.onDispose(() {
      _timer?.cancel();
      _timer = null;
      _lifecycle?.dispose();
      _lifecycle = null;
    });
    if (signedIn == null) return 0;
    _lifecycle = AppLifecycleListener(
      onResume: () {
        _foreground = true;
        refresh();
      },
      onHide: () => _foreground = false,
      onShow: () {
        _foreground = true;
        refresh();
      },
    );
    _timer = Timer.periodic(pollInterval, (_) {
      if (_foreground) refresh();
    });
    Future.microtask(refresh);
    return 0;
  }

  /// Ask the server again now (after an action that may have created or read notifications).
  void refresh() {
    ref.read(notificationsApiProvider).unreadCount().then((count) {
      if (ref.mounted) state = count;
    }, onError: (Object _) {});
  }

  /// Use a count the server just returned (mark read / mark all).
  void set(int count) => state = count;
}

final unreadNotificationsProvider = NotifierProvider<UnreadNotifications, int>(UnreadNotifications.new);
