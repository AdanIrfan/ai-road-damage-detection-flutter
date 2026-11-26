import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/tokens.dart';

enum ToastTone { success, error, info }

/// Short confirmations of actions ("Report accepted."), announced to screen readers. Anything the
/// user must act on stays on the page as an AppAlert instead (same rule as the React app).
abstract final class Toast {
  static final messengerKey = GlobalKey<ScaffoldMessengerState>();

  static void success(String message) => _show(ToastTone.success, message);
  static void error(String message) => _show(ToastTone.error, message);
  static void info(String message) => _show(ToastTone.info, message);

  static void _show(ToastTone tone, String message) {
    final messenger = messengerKey.currentState;
    if (messenger == null) return;
    final (icon, iconColor) = switch (tone) {
      ToastTone.success => (LucideIcons.circleCheck, Palette.success200),
      ToastTone.error => (LucideIcons.triangleAlert, Palette.road400),
      ToastTone.info => (LucideIcons.info, Palette.cobalt100),
    };
    // Errors stay longer: they usually need reading twice.
    final duration = switch (tone) {
      ToastTone.success => const Duration(seconds: 4),
      ToastTone.info => const Duration(seconds: 5),
      ToastTone.error => const Duration(seconds: 8),
    };
    messenger.showSnackBar(
      SnackBar(
        duration: duration,
        showCloseIcon: true,
        closeIconColor: Palette.inkOnDark,
        width: _width(messenger.context),
        content: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(icon, size: 16, color: iconColor),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
  }

  /// Bottom-right card on wide screens; full-width (with margins) on phones.
  static double? _width(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return width >= Breakpoints.lg ? 384 : null;
  }
}
