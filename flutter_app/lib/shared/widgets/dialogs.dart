import 'package:material_ui/material_ui.dart';

import '../../core/api/api_error.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import 'ui.dart';

/// Shows [child] as a bottom sheet on phones and a centred dialog on wider screens.
Future<T?> showAdaptiveSheet<T>(BuildContext context, {required WidgetBuilder builder, bool dismissible = true}) {
  final wide = MediaQuery.sizeOf(context).width >= Breakpoints.sm;
  if (wide) {
    return showDialog<T>(
      context: context,
      barrierDismissible: dismissible,
      builder: (context) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 512), child: builder(context)),
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    isDismissible: dismissible,
    enableDrag: dismissible,
    useSafeArea: true,
    builder: (context) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: builder(context),
    ),
  );
}

/// Dialog body: title, content and a scroll area.
class SheetBody extends StatelessWidget {
  const SheetBody({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(header: true, child: Text(title, style: context.text.titleLarge?.copyWith(fontSize: 18))),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

/// Asks for a reason or note and runs [onConfirm] with it. With [required], the text cannot be
/// empty. Errors from [onConfirm] are shown inside the dialog. Returns true when confirmed.
Future<bool> showReasonDialog(
  BuildContext context, {
  required String title,
  String? description,
  required String label,
  required bool required,
  required int maxLength,
  required String confirmLabel,
  bool danger = false,
  required Future<void> Function(String text) onConfirm,
}) async {
  final result = await showAdaptiveSheet<bool>(
    context,
    builder: (context) => _ReasonDialog(
      title: title,
      description: description,
      label: label,
      required: required,
      maxLength: maxLength,
      confirmLabel: confirmLabel,
      danger: danger,
      onConfirm: onConfirm,
    ),
  );
  return result ?? false;
}

class _ReasonDialog extends StatefulWidget {
  const _ReasonDialog({
    required this.title,
    required this.description,
    required this.label,
    required this.required,
    required this.maxLength,
    required this.confirmLabel,
    required this.danger,
    required this.onConfirm,
  });

  final String title;
  final String? description;
  final String label;
  final bool required;
  final int maxLength;
  final String confirmLabel;
  final bool danger;
  final Future<void> Function(String text) onConfirm;

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final _text = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final value = _text.text.trim();
    if (widget.required && value.isEmpty) {
      setState(() => _error = '${widget.label} is required.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onConfirm(value);
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      // 409: the record changed meanwhile; the page shows a "reload" banner, so close the dialog.
      if (error is ApiError && error.status == 409) {
        Navigator.of(context).pop(false);
        return;
      }
      setState(() {
        _error = errorMessage(error);
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_busy,
      child: SheetBody(
        title: widget.title,
        child: Gap(
          gap: 12,
          children: [
            if (widget.description != null) Text(widget.description!, style: context.text.bodyMedium?.copyWith(color: context.civic.textSecondary)),
            AppTextField(
              label: widget.label,
              controller: _text,
              optional: !widget.required,
              maxLines: 4,
              minLines: 4,
              maxLength: widget.maxLength,
              showCounter: true,
              autofocus: true,
            ),
            if (_error != null) AppAlert(_error!),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: [
                AppButton(label: 'Cancel', variant: ButtonVariant.secondary, onPressed: _busy ? null : () => Navigator.of(context).pop(false)),
                AppButton(
                  label: widget.confirmLabel,
                  variant: widget.danger ? ButtonVariant.danger : ButtonVariant.primary,
                  loading: _busy,
                  onPressed: _submit,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Simple yes/no confirmation (React `window.confirm`).
Future<bool> confirmAction(BuildContext context, {required String title, required String message, required String confirmLabel, bool danger = false}) async {
  final result = await showAdaptiveSheet<bool>(
    context,
    builder: (context) => SheetBody(
      title: title,
      child: Gap(
        gap: 16,
        children: [
          Text(message, style: context.text.bodyMedium),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            children: [
              AppButton(label: 'Cancel', variant: ButtonVariant.secondary, onPressed: () => Navigator.of(context).pop(false)),
              AppButton(label: confirmLabel, variant: danger ? ButtonVariant.danger : ButtonVariant.primary, onPressed: () => Navigator.of(context).pop(true)),
            ],
          ),
        ],
      ),
    ),
  );
  return result ?? false;
}
