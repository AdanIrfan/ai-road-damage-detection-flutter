import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format/labels.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../shared/widgets/brand.dart';
import '../../shared/widgets/ui.dart';

const _steps = [
  (LucideIcons.camera, '1. Report', 'Take a photo with your phone, or upload one and mark the place on a map. It takes about a minute.'),
  (
    LucideIcons.scanSearch,
    '2. Analysis and review',
    'The photo is analysed automatically for visible damage, then an administrator checks every report and decides.',
  ),
  (LucideIcons.wrench, '3. Repair, tracked', 'An engineer is assigned, records the work with photos, and an administrator confirms the repair.'),
];

const _roles = [
  (LucideIcons.users, 'Citizens', 'Report damage, see what was detected, and follow each report from submission to a confirmed repair.'),
  (LucideIcons.clipboardCheck, 'Administrators', 'Review reports with photo, location check and detections, assign engineers and confirm completed repairs.'),
  (LucideIcons.wrench, 'Maintenance engineers', 'See assigned jobs on a phone, update progress, add repair photos and message administrators.'),
];

const _features = [
  (
    LucideIcons.mapPin,
    'Location you can check',
    'Device GPS for live photos; for gallery photos the location stored in the picture is compared with the place you select.',
  ),
  (LucideIcons.bellRing, 'Updates at each step', 'In-app notifications and SMS when a report is accepted, delayed, not accepted or repaired.'),
  (
    LucideIcons.shieldCheck,
    'Private by design',
    'Photos are only shown to you, administrators and the assigned engineer. Location data is removed from the copies that are displayed.',
  ),
];

/// Public home page for visitors who are not logged in.
class LandingScreen extends StatelessWidget {
  const LandingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= Breakpoints.md;
    final pad = width >= Breakpoints.sm ? 24.0 : 16.0;

    Widget grid(List<Widget> children) => LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= Breakpoints.md - 2 * pad ? 3 : 1;
        final itemWidth = (constraints.maxWidth - (columns - 1) * 16) / columns;
        return Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [for (final w in children) SizedBox(width: itemWidth, child: w)],
        );
      },
    );

    Widget card(Widget child) => Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(Radii.lg),
      ),
      child: child,
    );

    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              color: c.chrome,
              child: SafeArea(
                bottom: false,
                child: ContentWidth(
                  maxWidth: 1152,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: pad),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          // Narrow phones: no tagline, and the two actions may wrap (larger text sizes).
                          child: Row(
                            children: [
                              Brand(onDark: true, showTagline: width >= 420),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Wrap(
                                  alignment: WrapAlignment.end,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    TextButton(
                                      onPressed: () => context.go('/login'),
                                      style: TextButton.styleFrom(
                                        foregroundColor: Palette.white,
                                        textStyle: const TextStyle(fontWeight: FontWeight.w600),
                                      ),
                                      child: const Text('Log in'),
                                    ),
                                    AppButton(label: 'Create account', onPressed: () => context.go('/register')),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: EdgeInsets.only(top: wide ? 64 : 40, bottom: wide ? 80 : 56),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                decoration: BoxDecoration(color: Palette.ink800, borderRadius: BorderRadius.circular(Radii.pill)),
                                child: const Text(
                                  'Road damage reporting and maintenance',
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0.4, color: Palette.road400),
                                ),
                              ),
                              const SizedBox(height: 16),
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 768),
                                child: Semantics(
                                  header: true,
                                  child: Text(
                                    'Report road damage. Follow it until it is repaired.',
                                    style: TextStyle(
                                      fontSize: wide ? 48 : 30,
                                      height: 1.15,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.6,
                                      color: Palette.white,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 672),
                                child: Text(
                                  'Potholes and cracks are often reported late or not at all. This system gives citizens a simple way to report them, '
                                  'helps administrators sort and assign the work, and lets engineers record each repair.',
                                  style: TextStyle(fontSize: wide ? 18 : 16, height: 1.5, color: Palette.inkOnDark),
                                ),
                              ),
                              const SizedBox(height: 28),
                              Wrap(
                                spacing: 12,
                                runSpacing: 12,
                                children: [
                                  AppButton(label: 'Report road damage', size: ButtonSize.lg, onPressed: () => context.go('/register')),
                                  OutlinedButton(
                                    onPressed: () => context.go('/login'),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: Palette.white,
                                      minimumSize: const Size(0, 48),
                                      side: const BorderSide(color: Palette.ink700),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.sm)),
                                      textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                                    ),
                                    child: const Text('I already have an account'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            ContentWidth(
              maxWidth: 1152,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: pad, vertical: wide ? 64 : 48),
                child: Gap(
                  gap: 56,
                  children: [
                    Gap(
                      gap: 24,
                      children: [
                        Semantics(header: true, child: Text('How it works', style: context.text.headlineSmall)),
                        grid([
                          for (final (icon, title, text) in _steps)
                            card(
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(color: Palette.ink900, borderRadius: BorderRadius.circular(Radii.lg)),
                                    child: Icon(icon, size: 20, color: Palette.road400),
                                  ),
                                  const SizedBox(height: 16),
                                  Text(title, style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                                  const SizedBox(height: 4),
                                  Text(text, style: context.text.bodyMedium?.copyWith(color: c.textSecondary)),
                                ],
                              ),
                            ),
                        ]),
                      ],
                    ),
                    Gap(
                      gap: 24,
                      children: [
                        Semantics(header: true, child: Text('Built for three roles', style: context.text.headlineSmall)),
                        grid([
                          for (final (icon, title, text) in _roles)
                            card(
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(icon, size: 24, color: c.accentText),
                                  const SizedBox(height: 12),
                                  Text(title, style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                                  const SizedBox(height: 4),
                                  Text(text, style: context.text.bodyMedium?.copyWith(color: c.textSecondary)),
                                ],
                              ),
                            ),
                        ]),
                        Text(
                          'Citizens create their own account. Engineer and administrator accounts are created by the road authority.',
                          style: context.text.bodyMedium?.copyWith(color: c.textMuted),
                        ),
                      ],
                    ),
                    grid([
                      for (final (icon, title, text) in _features)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Icon(icon, size: 20, color: c.text),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(title, style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                                  const SizedBox(height: 2),
                                  Text(text, style: context.text.bodyMedium?.copyWith(color: c.textSecondary)),
                                ],
                              ),
                            ),
                          ],
                        ),
                    ]),
                    AppCard(
                      accentTop: true,
                      title: 'About the automatic analysis',
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 768),
                        child: Text(
                          'Each photo is checked by a trained detection model for four kinds of damage: potholes, alligator cracks, longitudinal cracks '
                          'and transverse cracks. It can miss damage or mark something that is not damage, and the severity it suggests is an estimate, '
                          'not an engineering assessment. That is why an administrator reviews every report, and no report is ever rejected automatically.',
                          style: context.text.bodyMedium?.copyWith(color: c.textSecondary),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Container(
              decoration: BoxDecoration(
                color: c.surface,
                border: Border(top: BorderSide(color: c.border)),
              ),
              child: ContentWidth(
                maxWidth: 1152,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: pad, vertical: 24),
                  child: Text('$officialTitle · Final Year Project', style: TextStyle(fontSize: 12, color: c.textMuted)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
