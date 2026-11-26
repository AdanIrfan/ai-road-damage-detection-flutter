import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format/labels.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../data/models/engineer.dart';
import '../../data/models/report.dart';
import '../../shared/widgets/report_indicators.dart';
import '../../shared/widgets/report_photo.dart';
import '../../shared/widgets/ui.dart';

/// What the engineer should do next on a job, in a few words.
(String, bool) nextJobAction(EngineerJobListItem job, {required bool history}) {
  if (history) return ('View job', false);
  if (job.needsMoreWork) return ('Read the note and reopen', true);
  if (job.repairStatus == RepairStatus.PENDING) return ('Start work', true);
  if (job.repairStatus == RepairStatus.WORKING) return ('Add photos and complete', true);
  return ("Waiting for the administrator's check", false);
}

String jobTitle(List<String> damageClasses) => damageClasses.isNotEmpty ? damageClasses.map(damageClassLabel).join(', ') : 'Road damage';

/// Job cards for the engineer dashboard and history: large touch targets, one next action each.
class EngineerJobList extends StatelessWidget {
  const EngineerJobList({super.key, required this.jobs, this.history = false});

  final List<EngineerJobListItem> jobs;
  final bool history;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    return Gap(
      gap: 10,
      children: [
        for (final job in jobs)
          Builder(
            builder: (context) {
              final (label, primary) = nextJobAction(job, history: history);
              return Material(
                color: c.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(Radii.lg),
                  side: BorderSide(color: c.border),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => context.go('/engineer/jobs/${job.id}'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (job.needsMoreWork) Container(height: 3, color: c.road),
                      Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ReportThumb(image: job.image, size: 64),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                            child: Text(jobTitle(job.damageClasses), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                                          ),
                                          const SizedBox(width: 8),
                                          ReportRefText(job.id),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Wrap(
                                        spacing: 12,
                                        runSpacing: 6,
                                        crossAxisAlignment: WrapCrossAlignment.center,
                                        children: [
                                          SeverityIndicator(level: job.severity),
                                          if (job.needsMoreWork)
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                              decoration: BoxDecoration(color: c.roadSoft, borderRadius: BorderRadius.circular(Radii.pill)),
                                              child: Text(
                                                'Needs more work',
                                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c.roadText),
                                              ),
                                            ),
                                          if (!history && job.repairStatus != null) RepairPill(status: job.repairStatus!, attempt: job.currentAttempt),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${history ? 'Confirmed as completed' : 'Assigned ${formatDate(job.assignedAt)}'}${job.description != null ? ' · ${job.description}' : ''}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontSize: 12, color: c.textMuted),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Container(
                              constraints: const BoxConstraints(minHeight: 44),
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                              decoration: BoxDecoration(color: primary ? c.accent : c.surfaceMuted, borderRadius: BorderRadius.circular(Radii.sm)),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      label,
                                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: primary ? Palette.white : c.textSecondary),
                                    ),
                                  ),
                                  Icon(LucideIcons.chevronRight, size: 16, color: primary ? Palette.white : c.textSecondary),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}
