import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';

/// Six boxes for the SMS code. Typing moves forward, Backspace moves back, and a pasted or
/// auto-filled code (one-time-code) fills every box at once. The value is a plain digit string.
///
/// Implemented as ONE hidden text field drawn as six boxes, so paste, SMS autofill (Android/iOS)
/// and screen readers see a single input.
class OtpInput extends StatefulWidget {
  const OtpInput({super.key, required this.value, required this.onChanged, this.invalid = false, this.onCompleted});

  final String value;
  final ValueChanged<String> onChanged;
  final bool invalid;
  final VoidCallback? onCompleted;

  static const length = 6;

  @override
  State<OtpInput> createState() => _OtpInputState();
}

class _OtpInputState extends State<OtpInput> {
  late final TextEditingController _controller = TextEditingController(text: widget.value);
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void didUpdateWidget(covariant OtpInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != _controller.text) {
      _controller.value = TextEditingValue(
        text: widget.value,
        selection: TextSelection.collapsed(offset: widget.value.length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    final digits = widget.value.padRight(OtpInput.length).split('');
    // One accessible node: the label is merged onto the REAL (invisible) text field, which supplies
    // the value and the tap/focus actions. The drawn boxes are excluded, and so is the box-tap
    // gesture (pointer convenience only). Without this a screen reader found only a non-editable
    // "text field" and keyboard Tab skipped the code entirely.
    return MergeSemantics(
      child: Semantics(
        label: 'Verification code, ${OtpInput.length} digits',
        child: GestureDetector(
          excludeFromSemantics: true,
          onTap: () => _focus.requestFocus(),
          child: Stack(
            children: [
              Row(
                children: [
                  for (var i = 0; i < OtpInput.length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(
                      child: ExcludeSemantics(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 120),
                          height: 56,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: c.surface,
                            borderRadius: BorderRadius.circular(Radii.sm),
                            border: Border.all(
                              width: _focus.hasFocus && i == widget.value.length.clamp(0, OtpInput.length - 1) ? 2 : 1,
                              color: widget.invalid
                                  ? c.danger
                                  : _focus.hasFocus && i == widget.value.length.clamp(0, OtpInput.length - 1)
                                  ? c.accent
                                  : digits[i].trim().isNotEmpty
                                  ? c.inverse
                                  : c.borderStrong,
                            ),
                          ),
                          child: Text(
                            digits[i].trim(),
                            style: monoStyle(context, size: 24, color: c.text, weight: FontWeight.w500),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              // The real input: invisible, covering the boxes.
              Positioned.fill(
                child: Opacity(
                  opacity: 0,
                  // Opacity 0 would otherwise remove the field from the semantics tree.
                  alwaysIncludeSemantics: true,
                  child: TextField(
                    controller: _controller,
                    focusNode: _focus,
                    keyboardType: TextInputType.number,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    maxLength: OtpInput.length,
                    showCursor: false,
                    enableInteractiveSelection: true,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(OtpInput.length)],
                    decoration: const InputDecoration(counterText: '', border: InputBorder.none, filled: false),
                    onChanged: (text) {
                      widget.onChanged(text);
                      if (text.length == OtpInput.length) widget.onCompleted?.call();
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
