import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../widgets/brand.dart';

const _steps = [
  (LucideIcons.camera, 'Report', 'Photograph road damage and add its location.'),
  (LucideIcons.clipboardCheck, 'Review', 'The photo is analysed automatically and every report is checked by an administrator.'),
  (LucideIcons.wrench, 'Repair', 'An engineer is assigned and you can follow the progress.'),
];

/// Login, registration, verification and forced password change. Desktop: ink brand panel beside
/// the form. Phone: a compact ink header above the form.
class AuthLayout extends StatelessWidget {
  const AuthLayout({super.key, required this.title, this.subtitle, required this.child, this.footer});

  final String title;
  final String? subtitle;
  final Widget child;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.lg;
    final form = Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 448),
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: EdgeInsets.all(MediaQuery.sizeOf(context).width >= Breakpoints.sm ? 32 : 24),
                  decoration: BoxDecoration(
                    color: c.surface,
                    border: Border.all(color: c.border),
                    borderRadius: BorderRadius.circular(Radii.xl),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Semantics(header: true, child: Text(title, style: context.text.headlineSmall)),
                      if (subtitle != null) ...[const SizedBox(height: 4), Text(subtitle!, style: context.text.bodyMedium?.copyWith(color: c.textMuted))],
                      const SizedBox(height: 24),
                      child,
                    ],
                  ),
                ),
                if (footer != null) ...[const SizedBox(height: 20), Center(child: footer!)],
              ],
            ),
          ),
        ),
      ),
    );

    if (!wide) {
      return Scaffold(
        body: Column(
          children: [
            Container(
              width: double.infinity,
              color: c.chrome,
              padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 16, 20, 16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: InkWell(onTap: () => context.go('/'), child: const Brand(onDark: true)),
              ),
            ),
            Expanded(child: form),
          ],
        ),
      );
    }

    return Scaffold(
      body: Row(
        children: [
          Container(
            width: 416,
            color: c.chrome,
            padding: const EdgeInsets.all(40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(onTap: () => context.go('/'), child: const Brand(onDark: true)),
                const Spacer(),
                const Text(
                  'Road damage, reported and tracked to repair.',
                  style: TextStyle(fontSize: 24, height: 1.35, fontWeight: FontWeight.w700, color: Palette.white),
                ),
                const SizedBox(height: 32),
                for (final (icon, title, text) in _steps)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 20),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(color: Palette.ink800, borderRadius: BorderRadius.circular(Radii.sm)),
                          child: Icon(icon, size: 18, color: Palette.road400),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Palette.white),
                              ),
                              Text(text, style: const TextStyle(fontSize: 14, color: Palette.inkOnDark)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                const Spacer(),
                const Text(
                  'Severity shown in the app is an automatic estimate, not an engineering assessment.',
                  style: TextStyle(fontSize: 12, color: Palette.inkOnDark),
                ),
              ],
            ),
          ),
          Expanded(child: form),
        ],
      ),
    );
  }
}
