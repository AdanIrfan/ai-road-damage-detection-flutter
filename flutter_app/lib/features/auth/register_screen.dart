import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_error.dart';
import '../../core/providers.dart';
import '../../shared/layout/auth_layout.dart';
import '../../shared/widgets/ui.dart';
import 'verify_otp_screen.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _name = TextEditingController();
  final _mobile = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _submitting = false;
  String? _error;
  Map<String, String> _fields = const {};

  @override
  void dispose() {
    for (final c in [_name, _mobile, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _error = null);
    // Quick check on the device for a better experience; the server validates everything again.
    if (_password.text != _confirm.text) {
      setState(() => _fields = {'confirmPassword': 'Passwords do not match.'});
      return;
    }
    setState(() {
      _fields = const {};
      _submitting = true;
    });
    try {
      final result = await ref
          .read(authApiProvider)
          .register(fullName: _name.text, mobileNumber: _mobile.text, password: _password.text, confirmPassword: _confirm.text);
      if (!mounted) return;
      context.go(
        Uri(path: '/verify', queryParameters: {'mobile': result.mobileNumber ?? _mobile.text}).toString(),
        extra: VerifyArgs(resendAvailableAt: result.resendAvailableAt, notice: 'We sent a 6-digit code to your mobile number.'),
      );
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
    return AuthLayout(
      title: 'Create a citizen account',
      subtitle: 'Report road damage and follow its repair. You will verify your mobile number by SMS.',
      footer: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Text('Already have an account? '),
          LinkText('Log in', onTap: () => context.go('/login')),
        ],
      ),
      child: Gap(
        gap: 16,
        children: [
          if (_error != null) AppAlert(_error!),
          AppTextField(
            label: 'Full name',
            controller: _name,
            autofillHints: const [AutofillHints.name],
            icon: LucideIcons.userRound,
            textInputAction: TextInputAction.next,
            error: _fields['fullName'],
          ),
          AppTextField(
            label: 'Mobile number',
            controller: _mobile,
            keyboardType: TextInputType.phone,
            autofillHints: const [AutofillHints.telephoneNumber],
            placeholder: '+92 300 1234567',
            hint: 'Include your country code. We send a 6-digit code to this number.',
            icon: LucideIcons.phone,
            textInputAction: TextInputAction.next,
            error: _fields['mobileNumber'],
          ),
          AppTextField(
            label: 'Password',
            controller: _password,
            obscure: true,
            autofillHints: const [AutofillHints.newPassword],
            hint: 'At least 8 characters.',
            icon: LucideIcons.lock,
            textInputAction: TextInputAction.next,
            error: _fields['password'],
          ),
          AppTextField(
            label: 'Confirm password',
            controller: _confirm,
            obscure: true,
            autofillHints: const [AutofillHints.newPassword],
            icon: LucideIcons.lock,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            error: _fields['confirmPassword'],
          ),
          AppButton(label: 'Create account', size: ButtonSize.lg, expand: true, loading: _submitting, onPressed: _submit),
        ],
      ),
    );
  }
}
