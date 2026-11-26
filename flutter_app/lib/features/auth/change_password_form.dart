import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_error.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/providers.dart';
import '../../data/models/user.dart';
import '../../shared/widgets/ui.dart';

/// Changing the password logs out other devices; this device gets a fresh session.
class ChangePasswordForm extends ConsumerStatefulWidget {
  const ChangePasswordForm({super.key, required this.onChanged, this.currentLabel = 'Current password'});

  final ValueChanged<User> onChanged;
  final String currentLabel;

  @override
  ConsumerState<ChangePasswordForm> createState() => _ChangePasswordFormState();
}

class _ChangePasswordFormState extends ConsumerState<ChangePasswordForm> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  final _username = TextEditingController();
  bool _submitting = false;
  bool _success = false;
  String? _error;
  Map<String, String> _fields = const {};

  @override
  void dispose() {
    for (final c in [_current, _next, _confirm, _username]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _error = null;
      _success = false;
    });
    if (_next.text != _confirm.text) {
      setState(() => _fields = {'confirmNewPassword': 'Passwords do not match.'});
      return;
    }
    setState(() {
      _fields = const {};
      _submitting = true;
    });
    try {
      final user = await ref.read(authApiProvider).changePassword(currentPassword: _current.text, newPassword: _next.text, confirmNewPassword: _confirm.text);
      if (!mounted) return;
      _current.clear();
      _next.clear();
      _confirm.clear();
      setState(() => _success = true);
      widget.onChanged(user);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        if (error is ApiError) {
          _fields = {
            for (final e in error.fieldErrors.entries)
              if (e.value.isNotEmpty) e.key: e.value.first,
          };
        }
        _error = errorMessage(error);
      });
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    _username.text = ref.watch(currentUserProvider).mobileNumber;
    return AutofillGroup(
      child: Gap(
        gap: 16,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_error != null) AppAlert(_error!),
          if (_success) const AppAlert('Password changed. Other devices have been logged out.', tone: AlertTone.success),
          // Tells password managers which account this password belongs to; not part of the request.
          Offstage(
            child: TextField(controller: _username, autofillHints: const [AutofillHints.username], readOnly: true),
          ),
          AppTextField(
            label: widget.currentLabel,
            controller: _current,
            obscure: true,
            autofillHints: const [AutofillHints.password],
            error: _fields['currentPassword'],
          ),
          AppTextField(
            label: 'New password',
            controller: _next,
            obscure: true,
            autofillHints: const [AutofillHints.newPassword],
            hint: 'At least 8 characters.',
            error: _fields['newPassword'],
          ),
          AppTextField(
            label: 'Confirm new password',
            controller: _confirm,
            obscure: true,
            autofillHints: const [AutofillHints.newPassword],
            onSubmitted: (_) => _submit(),
            error: _fields['confirmNewPassword'],
          ),
          AppButton(label: 'Change password', loading: _submitting, onPressed: _submit),
        ],
      ),
    );
  }
}
