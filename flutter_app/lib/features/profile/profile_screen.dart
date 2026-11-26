import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_error.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/format/labels.dart';
import '../../core/providers.dart';
import '../../core/theme/tokens.dart';
import '../../data/models/user.dart';
import '../../shared/widgets/ui.dart';
import '../auth/change_password_form.dart';

BadgeTone accountStatusTone(AccountStatus s) => switch (s) {
  AccountStatus.PENDING_VERIFICATION => BadgeTone.amber,
  AccountStatus.ACTIVE => BadgeTone.green,
  AccountStatus.DEACTIVATED => BadgeTone.red,
};

/// The logged-in user's own profile. Each role sees only their own account.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  late final _name = TextEditingController(text: ref.read(currentUserProvider).fullName);
  bool _saving = false;
  bool _saved = false;
  String? _error;
  String? _nameError;

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _saved = false;
      _error = null;
      _nameError = null;
    });
    try {
      final updated = await ref.read(authApiProvider).updateProfile(_name.text);
      ref.read(authControllerProvider.notifier).setUser(updated);
      _name.text = updated.fullName;
      if (mounted) setState(() => _saved = true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _nameError = error is ApiError ? error.fieldError('fullName') : null;
          _error = errorMessage(error);
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final title = switch (user.role) {
      UserRole.CITIZEN => 'Citizen profile',
      UserRole.ENGINEER => 'Engineer profile',
      UserRole.ADMIN => 'Administrator profile',
    };

    final account = AppCard(
      title: 'Account',
      child: Gap(
        gap: 0,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth >= 480 ? (constraints.maxWidth - 16) / 2 : constraints.maxWidth;
              return Wrap(
                spacing: 16,
                runSpacing: 16,
                children: [
                  SizedBox(
                    width: w,
                    child: DetailItem(label: 'Role', child: Text(roleLabel(user.role))),
                  ),
                  SizedBox(
                    width: w,
                    child: DetailItem(
                      label: 'Status',
                      child: AppBadge(accountStatusLabel(user.status), tone: accountStatusTone(user.status)),
                    ),
                  ),
                  SizedBox(
                    width: w,
                    child: DetailItem(label: 'Mobile number', child: Text(user.mobileNumber)),
                  ),
                  SizedBox(
                    width: w,
                    child: DetailItem(
                      label: 'Mobile verified',
                      child: Text(user.mobileVerifiedAt == null ? 'Not verified by SMS' : formatDate(user.mobileVerifiedAt)),
                    ),
                  ),
                  SizedBox(
                    width: w,
                    child: DetailItem(label: 'Member since', child: Text(formatDate(user.createdAt))),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 24),
          const Divider(),
          const SizedBox(height: 20),
          Gap(
            gap: 16,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_error != null) AppAlert(_error!),
              if (_saved) const AppAlert('Profile updated.', tone: AlertTone.success),
              AppTextField(label: 'Full name', controller: _name, autofillHints: const [AutofillHints.name], error: _nameError),
              AppButton(label: 'Save changes', loading: _saving, onPressed: _name.text.trim() == user.fullName ? null : _save),
            ],
          ),
        ],
      ),
    );

    final password = AppCard(
      title: 'Change password',
      description: 'Other devices will be logged out.',
      child: ChangePasswordForm(onChanged: ref.read(authControllerProvider.notifier).setUser),
    );

    return Gap(
      gap: 24,
      children: [
        PageHeader(title: title, description: 'Your account details and password.'),
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth >= Breakpoints.lg - 300) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: account),
                  const SizedBox(width: 24),
                  Expanded(child: password),
                ],
              );
            }
            return Gap(gap: 24, children: [account, password]);
          },
        ),
      ],
    );
  }
}
