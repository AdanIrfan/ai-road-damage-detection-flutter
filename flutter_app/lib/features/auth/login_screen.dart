import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_error.dart';
import '../../core/auth/auth_controller.dart';
import '../../shared/layout/auth_layout.dart';
import '../../shared/widgets/ui.dart';
import 'verify_otp_screen.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.from, this.notice});

  /// In-app path to return to after logging in (already checked to be safe).
  final String? from;
  final String? notice;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _mobile = TextEditingController();
  final _password = TextEditingController();
  bool _submitting = false;
  String? _error;
  ApiError? _apiError;

  @override
  void dispose() {
    _mobile.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _submitting = true;
      _error = null;
      _apiError = null;
    });
    try {
      final user = await ref.read(authControllerProvider.notifier).login(_mobile.text, _password.text);
      if (!mounted) return;
      TextInput.finishAutofillContext();
      context.go(widget.from ?? homePathFor(user));
    } catch (error) {
      if (!mounted) return;
      if (error is ApiError && error.code == 'ACCOUNT_NOT_VERIFIED') {
        final number = '${error.details?['mobileNumber'] ?? _mobile.text}';
        context.go(
          Uri(path: '/verify', queryParameters: {'mobile': number}).toString(),
          extra: const VerifyArgs(notice: 'Your mobile number is not verified yet. Request a code to finish registration.'),
        );
        return;
      }
      setState(() {
        _apiError = error is ApiError ? error : null;
        _error = errorMessage(error);
      });
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      title: 'Log in',
      subtitle: 'Citizens, engineers and administrators log in with their mobile number and password.',
      footer: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Text('New citizen? '),
          LinkText('Create an account', onTap: () => context.go('/register')),
        ],
      ),
      child: Gap(
        gap: 16,
        children: [
          if (widget.notice != null) AppAlert(widget.notice!, tone: AlertTone.success),
          if (_error != null) AppAlert(_error!),
          AppTextField(
            label: 'Mobile number',
            controller: _mobile,
            keyboardType: TextInputType.phone,
            autofillHints: const [AutofillHints.telephoneNumber, AutofillHints.username],
            placeholder: '+92 300 1234567',
            hint: 'Include your country code.',
            icon: LucideIcons.phone,
            textInputAction: TextInputAction.next,
            error: _apiError?.fieldError('mobileNumber'),
          ),
          AppTextField(
            label: 'Password',
            controller: _password,
            obscure: true,
            autofillHints: const [AutofillHints.password],
            icon: LucideIcons.lock,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            error: _apiError?.fieldError('password'),
          ),
          AppButton(label: 'Log in', size: ButtonSize.lg, expand: true, loading: _submitting, onPressed: _submit),
        ],
      ),
    );
  }
}
