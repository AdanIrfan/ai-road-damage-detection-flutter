import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';

/// The Civic Ink component kit: one Flutter widget per React `components/ui.tsx` component.

enum ButtonVariant { primary, secondary, danger, ghost }

enum ButtonSize { sm, md, lg }

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    this.onPressed,
    this.variant = ButtonVariant.primary,
    this.size = ButtonSize.md,
    this.loading = false,
    this.icon,
    this.trailingIcon,
    this.expand = false,
    this.danger = false,
    this.tooltip,
  });

  final String label;
  final VoidCallback? onPressed;
  final ButtonVariant variant;
  final ButtonSize size;
  final bool loading;
  final IconData? icon;
  final IconData? trailingIcon;

  /// Full width (the main action on phones).
  final bool expand;

  /// A secondary button with danger-coloured text (React "Reject").
  final bool danger;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    final enabled = onPressed != null && !loading;
    final height = switch (size) {
      ButtonSize.sm => 36.0,
      ButtonSize.md => 40.0,
      ButtonSize.lg => 48.0,
    };
    final fontSize = size == ButtonSize.lg ? 16.0 : 14.0;
    final (bg, fg, border) = switch (variant) {
      ButtonVariant.primary => (c.accent, Palette.white, null),
      ButtonVariant.secondary => (c.surface, danger ? c.danger : c.text, danger ? c.dangerBorder : c.borderStrong),
      ButtonVariant.danger => (c.danger, Palette.white, null),
      ButtonVariant.ghost => (Colors.transparent, c.textSecondary, null),
    };

    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (loading) ...[
          SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: fg)),
          const SizedBox(width: 8),
        ] else if (icon != null) ...[
          Icon(icon, size: 18, color: fg),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontFamily: fontSans, fontWeight: FontWeight.w600, fontSize: fontSize, color: fg),
          ),
        ),
        if (trailingIcon != null) ...[const SizedBox(width: 6), Icon(trailingIcon, size: 16, color: fg)],
      ],
    );

    final button = Opacity(
      opacity: enabled ? 1 : 0.6,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.sm),
          side: border == null ? BorderSide.none : BorderSide(color: border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? onPressed : null,
          mouseCursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.forbidden,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: height),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: size == ButtonSize.sm ? 12 : (size == ButtonSize.lg ? 20 : 16)),
              child: Center(widthFactor: expand ? null : 1, child: content),
            ),
          ),
        ),
      ),
    );
    final semantic = Semantics(button: true, enabled: enabled, label: loading ? '$label, working' : null, child: button);
    final sized = expand ? SizedBox(width: double.infinity, child: semantic) : semantic;
    return tooltip == null ? sized : Tooltip(message: tooltip!, child: sized);
  }
}

/// Text link styled like the React "font-semibold text-cobalt-600" links.
class LinkText extends StatelessWidget {
  const LinkText(this.label, {super.key, required this.onTap, this.icon, this.size = 14});

  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = context.civic.accentText;
    return Semantics(
      link: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: size + 2, color: color), const SizedBox(width: 4)],
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: size),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    required this.label,
    this.controller,
    this.error,
    this.hint,
    this.placeholder,
    this.icon,
    this.obscure = false,
    this.keyboardType,
    this.autofillHints,
    this.textInputAction,
    this.onSubmitted,
    this.onChanged,
    this.maxLines = 1,
    this.minLines,
    this.maxLength,
    this.showCounter = false,
    this.enabled = true,
    this.optional = false,
    this.inputFormatters,
    this.autofocus = false,
  });

  final String label;
  final TextEditingController? controller;
  final String? error;
  final String? hint;
  final String? placeholder;
  final IconData? icon;
  final bool obscure;
  final TextInputType? keyboardType;
  final Iterable<String>? autofillHints;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final int maxLines;
  final int? minLines;
  final int? maxLength;
  final bool showCounter;
  final bool enabled;
  final bool optional;
  final List<TextInputFormatter>? inputFormatters;
  final bool autofocus;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  // Password fields can be revealed, so typing mistakes are easy to spot on a phone.
  bool _revealed = false;

  static const double _revealButtonSize = 48;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // The visible label is announced as the field's own label (below), not separately.
        ExcludeSemantics(
          child: Text.rich(
            TextSpan(
              text: widget.label,
              children: [
                if (widget.optional)
                  TextSpan(
                    text: ' (optional)',
                    style: TextStyle(fontWeight: FontWeight.w400, color: c.textMuted),
                  ),
              ],
            ),
            style: context.text.titleSmall,
          ),
        ),
        const SizedBox(height: 6),
        // MergeSemantics puts the label on the editable field's OWN node. A separate
        // `Semantics(textField: true)` would create a second, non-editable "text field" that carries
        // the label (a disabled <input> on the web) and leave the real field unnamed. The reveal
        // button is kept OUTSIDE the merged subtree (drawn over the reserved suffix space) so it stays
        // a separate, tappable control for screen readers.
        Stack(
          children: [
            MergeSemantics(
              child: Semantics(
                label: widget.optional ? '${widget.label} (optional)' : widget.label,
                child: TextField(
                  controller: widget.controller,
                  obscureText: widget.obscure && !_revealed,
                  enableSuggestions: !widget.obscure,
                  autocorrect: !widget.obscure,
                  keyboardType: widget.keyboardType,
                  autofillHints: widget.autofillHints,
                  textInputAction: widget.textInputAction,
                  onSubmitted: widget.onSubmitted,
                  onChanged: widget.onChanged,
                  maxLines: widget.obscure ? 1 : widget.maxLines,
                  minLines: widget.minLines,
                  maxLength: widget.maxLength,
                  enabled: widget.enabled,
                  autofocus: widget.autofocus,
                  inputFormatters: widget.inputFormatters,
                  style: context.text.bodyMedium,
                  buildCounter: widget.showCounter && widget.maxLength != null
                      ? (context, {required currentLength, required isFocused, maxLength}) => Text('$currentLength / $maxLength', style: monoStyle(context))
                      : (context, {required currentLength, required isFocused, maxLength}) => null,
                  decoration: InputDecoration(
                    hintText: widget.placeholder,
                    errorText: widget.error,
                    helperText: widget.error == null ? widget.hint : null,
                    constraints: const BoxConstraints(minHeight: 44),
                    prefixIcon: widget.icon == null ? null : Icon(widget.icon, size: 18, color: c.textMuted),
                    // Reserves the reveal button's space; the button itself is drawn on top (below).
                    suffixIcon: widget.obscure ? const SizedBox.square(dimension: _revealButtonSize) : null,
                  ),
                ),
              ),
            ),
            if (widget.obscure)
              Positioned(
                top: 0,
                right: 0,
                child: IconButton(
                  constraints: const BoxConstraints.tightFor(width: _revealButtonSize, height: _revealButtonSize),
                  tooltip: _revealed ? 'Hide ${widget.label.toLowerCase()}' : 'Show ${widget.label.toLowerCase()}',
                  onPressed: () => setState(() => _revealed = !_revealed),
                  icon: Icon(_revealed ? LucideIcons.eyeOff : LucideIcons.eye, size: 18, color: c.textMuted),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

enum AlertTone { error, success, info }

class AppAlert extends StatelessWidget {
  const AppAlert(this.message, {super.key, this.tone = AlertTone.error, this.child, this.action});

  final String message;
  final AlertTone tone;

  /// Rich content instead of [message].
  final Widget? child;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    final (bg, border, fg, icon) = switch (tone) {
      AlertTone.error => (c.dangerSoft, c.dangerBorder, c.danger, LucideIcons.triangleAlert),
      AlertTone.success => (c.successSoft, c.successBorder, c.success, LucideIcons.circleCheck),
      AlertTone.info => (c.accentSoft, c.border, c.text, LucideIcons.info),
    };
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: bg,
          border: Border.all(color: border),
          borderRadius: BorderRadius.circular(Radii.sm),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(icon, size: 16, color: fg),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  child ?? Text(message, style: context.text.bodyMedium?.copyWith(color: fg)),
                  if (action != null) ...[const SizedBox(height: 6), action!],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AppCard extends StatelessWidget {
  const AppCard({super.key, this.title, this.description, this.actions, required this.child, this.flush = false, this.accentTop = false});

  final String? title;
  final String? description;
  final Widget? actions;
  final Widget child;

  /// No inner padding, for maps and photos that run to the card's edge.
  final bool flush;

  /// The road-yellow top line used for "needs attention" panels.
  final bool accentTop;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    final hasHeader = title != null || actions != null;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(Radii.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (accentTop) Container(height: 3, color: c.road),
          if (hasHeader)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.start,
                spacing: 12,
                runSpacing: 8,
                children: [
                  if (title != null)
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 640),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(title!, style: context.text.titleMedium),
                          if (description != null) ...[const SizedBox(height: 2), Text(description!, style: context.text.bodySmall)],
                        ],
                      ),
                    ),
                  ?actions,
                ],
              ),
            ),
          if (flush) child else Padding(padding: hasHeader ? const EdgeInsets.fromLTRB(20, 0, 20, 20) : const EdgeInsets.all(20), child: child),
        ],
      ),
    );
  }
}

enum BadgeTone { green, red, amber, slate, blue }

/// Small tinted chip for flags and account states. Report status and severity have their own
/// indicators (see report_indicators.dart).
class AppBadge extends StatelessWidget {
  const AppBadge(this.label, {super.key, required this.tone});

  final String label;
  final BadgeTone tone;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    final (bg, fg, ring) = switch (tone) {
      BadgeTone.green => (c.successSoft, c.success, c.successBorder),
      BadgeTone.red => (c.dangerSoft, c.danger, c.dangerBorder),
      BadgeTone.amber => (c.roadSoft, c.roadText, c.road.withValues(alpha: 0.5)),
      BadgeTone.slate => (c.surfaceMuted, c.textSecondary, c.border),
      BadgeTone.blue => (c.accentSoft, c.accentText, c.border),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(Radii.pill),
        border: Border.all(color: ring),
      ),
      child: Text(
        label,
        maxLines: 1,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg, height: 1.5),
      ),
    );
  }
}

/// Page title row: title, optional description, and actions on the right (below on phones).
class PageHeader extends StatelessWidget {
  const PageHeader({super.key, required this.title, this.description, this.actions = const []});

  final String title;
  final String? description;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: 16,
      runSpacing: 12,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(header: true, child: Text(title, style: context.text.headlineSmall)),
              if (description != null) ...[
                const SizedBox(height: 4),
                Text(description!, style: context.text.bodyMedium?.copyWith(color: context.civic.textMuted)),
              ],
            ],
          ),
        ),
        if (actions.isNotEmpty) Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: actions),
      ],
    );
  }
}

/// Grey placeholder block shown while content loads (gently pulsing; still when the platform asks
/// for reduced motion).
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.width, this.height = 16, this.radius = Radii.sm});

  final double? width;
  final double height;
  final double radius;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = context.civic.border;
    return ExcludeSemantics(
      child: FadeTransition(
        opacity: Tween(begin: 1.0, end: 0.55).animate(_controller),
        child: Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(color: base, borderRadius: BorderRadius.circular(widget.radius)),
        ),
      ),
    );
  }
}

/// A few skeleton rows with a screen-reader "Loading" label.
class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key, this.rows = 4});

  final int rows;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading',
      child: Column(
        children: [
          for (var i = 0; i < rows; i++)
            Padding(
              padding: EdgeInsets.only(bottom: i == rows - 1 ? 0 : 12),
              child: const Row(
                children: [
                  Skeleton(width: 48, height: 48),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FractionallySizedBox(widthFactor: 0.4, child: Skeleton()),
                        SizedBox(height: 8),
                        FractionallySizedBox(widthFactor: 0.6, child: Skeleton(height: 12)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, this.icon, required this.title, this.description, this.action});

  final IconData? icon;
  final String title;
  final String? description;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(color: c.surfaceMuted, borderRadius: BorderRadius.circular(Radii.lg)),
              child: Icon(icon, size: 24, color: c.textMuted),
            ),
            const SizedBox(height: 12),
          ],
          Text(title, textAlign: TextAlign.center, style: context.text.titleSmall),
          if (description != null) ...[
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 384),
              child: Text(
                description!,
                textAlign: TextAlign.center,
                style: context.text.bodyMedium?.copyWith(color: c.textMuted),
              ),
            ),
          ],
          if (action != null) ...[const SizedBox(height: 14), action!],
        ],
      ),
    );
  }
}

/// Initials in a circle. Decorative: the name is always shown next to it.
class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.name, this.dark = false, this.size = 36});

  final String name;
  final bool dark;
  final double size;

  static String initials(String name) => name.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).take(2).map((p) => p[0].toUpperCase()).join();

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(shape: BoxShape.circle, color: dark ? Palette.ink700 : c.border),
        child: Text(
          initials(name),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: dark ? Palette.white : c.text),
        ),
      ),
    );
  }
}

class Spinner extends StatelessWidget {
  const Spinner({super.key, this.size = 24, this.color});

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: CircularProgressIndicator(strokeWidth: size > 20 ? 3 : 2, color: color ?? context.civic.accent),
  );
}

class FullPageSpinner extends StatelessWidget {
  const FullPageSpinner({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Semantics(
      label: 'Loading',
      child: const Center(child: Spinner(size: 32)),
    ),
  );
}

/// Shown instead of any page while the server cannot be reached at start-up (the session is
/// unknown, so neither the signed-in pages nor the login form would be honest).
class ServerUnreachablePage extends StatefulWidget {
  const ServerUnreachablePage({super.key, required this.onRetry});

  final Future<void> Function() onRetry;

  @override
  State<ServerUnreachablePage> createState() => _ServerUnreachablePageState();
}

class _ServerUnreachablePageState extends State<ServerUnreachablePage> {
  bool _retrying = false;

  Future<void> _retry() async {
    setState(() => _retrying = true);
    try {
      await widget.onRetry();
    } finally {
      if (mounted) setState(() => _retrying = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(header: true, child: Text('Cannot reach the server', style: context.text.titleLarge)),
              const SizedBox(height: 8),
              Text('Check your connection and try again. Nothing has been changed.', style: context.text.bodyMedium),
              const SizedBox(height: 20),
              AppButton(label: 'Try again', loading: _retrying, onPressed: _retrying ? null : _retry),
            ],
          ),
        ),
      ),
    ),
  );
}

/// "N items · page x of y" with Previous/Next buttons. Renders nothing when there are no items.
class PaginationBar extends StatelessWidget {
  const PaginationBar({
    super.key,
    required this.page,
    required this.pageSize,
    required this.total,
    required this.noun,
    required this.onPage,
    this.loading = false,
  });

  final int page;
  final int pageSize;
  final int total;
  final String noun;
  final ValueChanged<int> onPage;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    if (total == 0) return const SizedBox.shrink();
    final totalPages = (total / pageSize).ceil().clamp(1, 1 << 31);
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.only(top: 16),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: context.civic.border)),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          Text(
            '$total $noun${total == 1 ? '' : 's'} · page $page of $totalPages',
            style: context.text.bodyMedium?.copyWith(color: context.civic.textSecondary),
          ),
          Wrap(
            spacing: 8,
            children: [
              AppButton(
                label: 'Previous',
                variant: ButtonVariant.secondary,
                size: ButtonSize.sm,
                onPressed: page <= 1 || loading ? null : () => onPage(page - 1),
              ),
              AppButton(
                label: 'Next',
                variant: ButtonVariant.secondary,
                size: ButtonSize.sm,
                onPressed: page >= totalPages || loading ? null : () => onPage(page + 1),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Rounded filter chip (status chips, quick views). Selected = solid ink.
class FilterPill extends StatelessWidget {
  const FilterPill({super.key, required this.label, required this.selected, required this.onTap, this.count});

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? c.inverse : c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.pill),
          side: BorderSide(color: selected ? c.inverse : c.borderStrong),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 36),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: selected ? c.onInverse : c.text),
                ),
                if (count != null) ...[const SizedBox(width: 6), Text('$count', style: monoStyle(context, color: selected ? c.chromeText : c.textMuted))],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Two-to-three option toggle (List / Map).
class SegmentedToggle<T> extends StatelessWidget {
  const SegmentedToggle({super.key, required this.value, required this.options, required this.onChanged});

  final T value;
  final List<(T, String, IconData)> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.borderStrong),
        borderRadius: BorderRadius.circular(Radii.sm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (option, label, icon) in options)
            Semantics(
              selected: option == value,
              button: true,
              child: Material(
                color: option == value ? c.inverse : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
                child: InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: () => onChanged(option),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 36),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icon, size: 16, color: option == value ? c.onInverse : c.textSecondary),
                        const SizedBox(width: 6),
                        Text(
                          label,
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: option == value ? c.onInverse : c.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A labelled dropdown (React `<select>`).
class AppSelect<T> extends StatelessWidget {
  const AppSelect({super.key, required this.value, required this.options, required this.onChanged, this.label, this.semanticLabel, this.width});

  final T value;
  final List<(T, String)> options;
  final ValueChanged<T> onChanged;
  final String? label;
  final String? semanticLabel;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    final field = Container(
      width: width,
      constraints: const BoxConstraints(minHeight: 40),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.borderStrong),
        borderRadius: BorderRadius.circular(Radii.sm),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: width != null,
          isDense: true,
          borderRadius: BorderRadius.circular(Radii.lg),
          dropdownColor: c.surface,
          icon: Icon(LucideIcons.chevronDown, size: 16, color: c.textMuted),
          style: context.text.bodyMedium,
          items: [
            for (final (v, text) in options)
              DropdownMenuItem<T>(
                value: v,
                child: Text(text, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (v) {
            if (v != null || null is T) onChanged(v as T);
          },
        ),
      ),
    );
    final labelled = label == null
        ? field
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label!,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.textSecondary),
              ),
              const SizedBox(height: 4),
              field,
            ],
          );
    return Semantics(label: semanticLabel ?? label, child: labelled);
  }
}

/// Label/value pair used in detail cards (React `<dl>`).
class DetailItem extends StatelessWidget {
  const DetailItem({super.key, required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(label, style: context.text.bodyMedium?.copyWith(color: context.civic.textMuted)),
      const SizedBox(height: 4),
      DefaultTextStyle.merge(
        style: const TextStyle(fontWeight: FontWeight.w500),
        child: child,
      ),
    ],
  );
}

/// Content column with the React app's max widths, centred.
class ContentWidth extends StatelessWidget {
  const ContentWidth({super.key, required this.child, this.maxWidth = 1280});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: child,
    ),
  );
}

/// Vertical list with a fixed gap (React `space-y-*`).
class Gap extends StatelessWidget {
  const Gap({super.key, required this.children, this.gap = 20, this.crossAxisAlignment = CrossAxisAlignment.stretch});

  final List<Widget> children;
  final double gap;
  final CrossAxisAlignment crossAxisAlignment;

  @override
  Widget build(BuildContext context) {
    final visible = children.where((w) => w is! SizedBox || (w.width != 0 || w.height != 0)).toList();
    return Column(
      crossAxisAlignment: crossAxisAlignment,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < visible.length; i++) ...[if (i > 0) SizedBox(height: gap), visible[i]],
      ],
    );
  }
}

/// 3/5 + 2/5 columns on wide screens (React `lg:grid-cols-5`), stacked on phones.
class TwoColumns extends StatelessWidget {
  const TwoColumns({super.key, required this.left, required this.right, this.breakpoint = Breakpoints.lg - 64});

  final List<Widget> left;
  final List<Widget> right;
  final double breakpoint;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= breakpoint) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 3, child: Gap(children: left)),
              const SizedBox(width: 20),
              Expanded(flex: 2, child: Gap(children: right)),
            ],
          );
        }
        return Gap(children: [...left, ...right]);
      },
    );
  }
}
