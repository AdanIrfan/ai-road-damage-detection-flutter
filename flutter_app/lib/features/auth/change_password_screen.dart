import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/auth/auth_controller.dart';
import '../../shared/layout/auth_layout.dart';
import '../../shared/widgets/ui.dart';
import 'change_password_form.dart';

/// Shown to accounts with an admin-set temporary password until they choose their own.
class ChangePasswordScreen extends ConsumerWidget {
  const ChangePasswordScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AuthLayout(
      title: 'Choose a new password',
      subtitle: 'Your account was created with a temporary password. Choose your own password to continue.',
      footer: TextButton(
        onPressed: () async {
          await ref.read(authControllerProvider.notifier).logout();
          if (context.mounted) context.go('/login');
        },
        child: const Text('Log out'),
      ),
      child: Gap(
        gap: 16,
        children: [
          const AppAlert('Use the temporary password you were given as the current password.', tone: AlertTone.info),
          ChangePasswordForm(
            currentLabel: 'Temporary password',
            onChanged: (user) {
              ref.read(authControllerProvider.notifier).setUser(user);
              context.go('/');
            },
          ),
        ],
      ),
    );
  }
}
