import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_error.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/layout/auth_layout.dart';
import '../../shared/widgets/ui.dart';
import 'otp_input.dart';

/// Extra navigation data for /verify (not part of the URL).
class VerifyArgs {
  const VerifyArgs({this.resendAvailableAt, this.notice});
  final DateTime? resendAvailableAt;
  final String? notice;
}

int _secondsUntil(DateTime? at) => at == null ? 0 : at.difference(DateTime.now()).inMilliseconds.clamp(0, 1 << 31) ~/ 1000;

class VerifyOtpScreen extends ConsumerStatefulWidget {
  const VerifyOtpScreen({super.key, required this.mobile, this.args});

  final String mobile;
  final VerifyArgs? args;

  @override
  ConsumerState<VerifyOtpScreen> createState() => _VerifyOtpScreenState();
}

class _VerifyOtpScreenState extends ConsumerState<VerifyOtpScreen> {
  late final _mobile = TextEditingController(text: widget.mobile);
  String _code = '';
  bool _submitting = false;
  bool _resending = false;
  String? _error;
  String? _notice;
  Map<String, String> _fields = const {};
  late int _cooldown = _secondsUntil(widget.args?.resendAvailableAt);
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _notice = widget.args?.notice;
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    if (_cooldown <= 0) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _cooldown = (_cooldown - 1).clamp(0, 1 << 31));
      if (_cooldown <= 0) t.cancel();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _mobile.dispose();
    super.dispose();
  }

  Map<String, String> _firstErrors(ApiError e) => {
    for (final x in e.fieldErrors.entries)
      if (x.value.isNotEmpty) x.key: x.value.first,
  };

  Future<void> _verify() async {
    if (_code.length != OtpInput.length || _submitting) return;
    setState(() {
      _submitting = true;
      _error = null;
      _fields = const {};
    });
    try {
      await ref.read(authApiProvider).verifyOtp(_mobile.text, _code);
      if (mounted) context.go('/login', extra: 'Your mobile number is verified. You can now log in.');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        if (error is ApiError) {
          _fields = _firstErrors(error);
          final remaining = error.details?['attemptsRemaining'];
          _error = remaining is num ? '${error.message} $remaining attempt(s) left.' : error.message;
        } else {
          _error = errorMessage(error);
        }
      });
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _resend() async {
    setState(() {
      _resending = true;
      _error = null;
      _notice = null;
    });
    try {
      final result = await ref.read(authApiProvider).resendOtp(_mobile.text);
      if (!mounted) return;
      setState(() {
        _notice = result.message ?? 'A new code has been sent.';
        _cooldown = result.resendAvailableAt != null ? _secondsUntil(result.resendAvailableAt) : 60;
        _code = '';
      });
      _startTimer();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        if (error is ApiError) {
          _fields = _firstErrors(error);
          final retry = error.details?['retryAfterSeconds'];
          if (retry is num) _cooldown = retry.toInt();
        }
        _error = errorMessage(error);
      });
      _startTimer();
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      title: 'Verify your mobile number',
      subtitle: 'Enter the 6-digit code we sent by SMS. Codes expire after 10 minutes.',
      footer: LinkText('Back to log in', onTap: () => context.go('/login')),
      child: Gap(
        gap: 16,
        children: [
          if (_notice != null) AppAlert(_notice!, tone: AlertTone.success),
          if (_error != null) AppAlert(_error!),
          AppTextField(
            label: 'Mobile number',
            controller: _mobile,
            keyboardType: TextInputType.phone,
            autofillHints: const [AutofillHints.telephoneNumber],
            icon: LucideIcons.phone,
            onChanged: (_) => setState(() {}),
            error: _fields['mobileNumber'],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Verification code', style: context.text.titleSmall),
              const SizedBox(height: 6),
              OtpInput(value: _code, invalid: _fields['code'] != null, onChanged: (v) => setState(() => _code = v), onCompleted: _verify),
              if (_fields['code'] != null) ...[const SizedBox(height: 6), Text(_fields['code']!, style: TextStyle(fontSize: 14, color: context.civic.danger))],
            ],
          ),
          AppButton(label: 'Verify', size: ButtonSize.lg, expand: true, loading: _submitting, onPressed: _code.length == OtpInput.length ? _verify : null),
          AppButton(
            label: _cooldown > 0 ? 'Resend code in $_cooldown s' : 'Resend code',
            variant: ButtonVariant.secondary,
            expand: true,
            loading: _resending,
            onPressed: _cooldown > 0 || _mobile.text.isEmpty ? null : _resend,
          ),
        ],
      ),
    );
  }
}
