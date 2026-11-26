import 'package:material_ui/material_ui.dart';

import '../../core/format/labels.dart';
import '../../core/format/severity_explainer.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../data/models/admin.dart';
import '../../data/models/report.dart';
import 'report_indicators.dart';
import 'report_photo.dart';
import 'ui.dart';

/// Explains the stored severity estimate: the score, where it sits against the two thresholds,
/// and what each detection contributed (image share × confidence × class weight).
///
/// Nothing is invented: the score and detections come from the backend, and the breakdown is only
/// shown when its parts add up to the stored score. Everything is labelled an estimate.
class SeverityExplanation extends StatelessWidget {
  const SeverityExplanation({super.key, required this.status, required this.level, required this.score, required this.detections, this.citizen = false});

  final AiAnalysisStatus status;

  /// The automatic estimate (never the admin's correction).
  final SeverityLevel? level;
  final double? score;
  final List<Detection> detections;
  final bool citizen;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    final body = context.text.bodyMedium?.copyWith(color: c.textSecondary);
    if (status == AiAnalysisStatus.FAILED) {
      return Text('No estimate: the automatic analysis was not available for this report.', style: body);
    }
    if (level == null || score == null) {
      return Text(
        'No estimate: no damage was detected automatically.${citizen ? ' This does not mean there is no damage; an administrator looks at every photo.' : ''}',
        style: body,
      );
    }
    final breakdown = explainSeverity(detections, score!);
    const medium = SeverityExplainer.mediumThreshold;
    const high = SeverityExplainer.highThreshold;
    double frac(double v) => (v / SeverityExplainer.scaleMax).clamp(0, 1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 8,
          children: [
            Text(
              score!.toStringAsFixed(3),
              style: monoStyle(context, size: 24, color: c.text, weight: FontWeight.w500),
            ),
            Text('score, which gives an estimate of ${severityLabel(level!).toLowerCase()}', style: context.text.bodySmall),
          ],
        ),
        const SizedBox(height: 10),
        Semantics(
          label: 'Score ${score!.toStringAsFixed(3)}. Medium starts at $medium, high starts at $high.',
          excludeSemantics: true,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              return SizedBox(
                height: 40,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 4,
                      child: Container(
                        height: 10,
                        decoration: BoxDecoration(color: c.border, borderRadius: BorderRadius.circular(Radii.pill)),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      top: 4,
                      width: w * frac(score!),
                      child: Container(
                        height: 10,
                        decoration: BoxDecoration(color: severityColor(level!), borderRadius: BorderRadius.circular(Radii.pill)),
                      ),
                    ),
                    for (final t in [medium, high])
                      Positioned(
                        left: w * frac(t) - 1,
                        top: 0,
                        child: Container(width: 2, height: 18, color: c.text),
                      ),
                    Positioned(left: 0, top: 24, child: Text('Low', style: monoStyle(context, size: 11))),
                    Positioned(
                      left: w * frac(medium) - 30,
                      top: 24,
                      child: Text('$medium Medium', style: monoStyle(context, size: 11)),
                    ),
                    Positioned(
                      left: (w * frac(high) - 24).clamp(0, w - 60),
                      top: 24,
                      child: Text('$high High', style: monoStyle(context, size: 11)),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        if (breakdown.consistent)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 320),
              child: DataTable(
                headingRowHeight: 32,
                dataRowMinHeight: 32,
                dataRowMaxHeight: 40,
                horizontalMargin: 0,
                columnSpacing: 16,
                headingTextStyle: context.text.labelSmall?.copyWith(letterSpacing: 0.8),
                columns: const [
                  DataColumn(label: Text('DETECTION')),
                  DataColumn(label: Text('SHARE'), numeric: true),
                  DataColumn(label: Text('CONF.'), numeric: true),
                  DataColumn(label: Text('WEIGHT'), numeric: true),
                  DataColumn(label: Text('PART'), numeric: true),
                ],
                rows: [
                  for (final p in breakdown.parts)
                    DataRow(
                      cells: [
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              DetectionSwatch(p.detection.className),
                              const SizedBox(width: 8),
                              Text(damageClassLabel(p.detection.className), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                            ],
                          ),
                        ),
                        DataCell(Text('${(p.detection.areaFraction * 100).toStringAsFixed(1)}%', style: monoStyle(context, size: 13, color: c.text))),
                        DataCell(Text(formatConfidence(p.detection.confidence), style: monoStyle(context, size: 13, color: c.text))),
                        DataCell(Text(p.weight.toStringAsFixed(1), style: monoStyle(context, size: 13, color: c.text))),
                        DataCell(Text(p.part.toStringAsFixed(3), style: monoStyle(context, size: 13, color: c.text))),
                      ],
                    ),
                ],
              ),
            ),
          )
        else
          Text(
            'The per-detection breakdown is not shown because the scoring settings have changed since this report was analysed.',
            style: context.text.bodySmall,
          ),
        const SizedBox(height: 8),
        Text(
          'Each detection adds its share of the photo × confidence × a class weight (pothole 1.0, alligator crack 0.8, '
          'longitudinal and transverse crack 0.5). This is an automatic estimate from one photo, not an engineering measurement'
          '${citizen ? '; an administrator reviews every report.' : '.'}',
          style: context.text.bodySmall?.copyWith(fontSize: 12),
        ),
      ],
    );
  }
}

/// Report status history (oldest first): who changed what, when, and why.
class StatusTimeline extends StatelessWidget {
  const StatusTimeline({super.key, required this.entries});

  final List<StatusHistoryEntry> entries;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    return Gap(
      gap: 12,
      children: [
        for (final e in entries)
          Container(
            padding: const EdgeInsets.only(left: 12),
            decoration: BoxDecoration(
              border: Border(left: BorderSide(color: c.border, width: 2)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  e.fromStatus == null
                      ? 'Submitted'
                      : e.fromStatus == e.toStatus
                      ? 'Kept ${reportStatusLabel(e.toStatus).toLowerCase()}'
                      : '${reportStatusLabel(e.fromStatus!)} → ${reportStatusLabel(e.toStatus)}',
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
                Text(
                  '${formatDate(e.createdAt)}${e.changedBy != null ? ' · ${e.changedBy!.fullName}' : ''}',
                  style: context.text.bodySmall?.copyWith(fontSize: 12),
                ),
                if (e.note != null) ...[const SizedBox(height: 4), Text(e.note!, style: context.text.bodyMedium?.copyWith(color: c.textSecondary))],
              ],
            ),
          ),
      ],
    );
  }
}

/// Repair work grouped by attempt, newest first. The current attempt is open; earlier attempts
/// are collapsed but always available as evidence.
class RepairAttempts extends StatelessWidget {
  const RepairAttempts({super.key, required this.attempts});

  final List<RepairAttempt> attempts;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    if (attempts.isEmpty) {
      return Text('No repair work has been assigned yet.', style: context.text.bodyMedium?.copyWith(color: c.textMuted));
    }
    return Gap(
      gap: 12,
      children: [
        for (final a in attempts)
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: c.surface,
              border: Border.all(color: c.border),
              borderRadius: BorderRadius.circular(Radii.sm),
            ),
            child: Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                initiallyExpanded: a.isCurrent,
                tilePadding: const EdgeInsets.symmetric(horizontal: 12),
                childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                shape: const Border(),
                collapsedShape: const Border(),
                title: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Text('Attempt ${a.attempt}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                    if (a.isCurrent) const AppBadge('Current', tone: BadgeTone.blue),
                    if (a.engineer != null) Text('· ${a.engineer!.fullName}', style: TextStyle(color: c.textMuted, fontSize: 14)),
                    Text('· ${plural(a.photos.length, 'photo')}', style: TextStyle(color: c.textMuted, fontSize: 14)),
                  ],
                ),
                children: [
                  Divider(color: c.border),
                  const SizedBox(height: 8),
                  if (a.photos.isEmpty)
                    Text('No photos for this attempt yet.', style: context.text.bodyMedium?.copyWith(color: c.textMuted))
                  else
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final columns = constraints.maxWidth >= 560 ? 3 : 2;
                        final width = (constraints.maxWidth - (columns - 1) * 8) / columns;
                        return Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final p in a.photos)
                              SizedBox(
                                width: width,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    ReportPhoto(image: p.image, alt: 'Repair photo, attempt ${p.attempt}'),
                                    const SizedBox(height: 4),
                                    Text('${p.uploadedBy.fullName} · ${formatDate(p.createdAt)}', style: context.text.bodySmall?.copyWith(fontSize: 12)),
                                  ],
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  if (a.updates.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Gap(
                      gap: 8,
                      children: [
                        for (final u in a.updates)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: u.kind == RepairUpdateKind.ADMIN_FEEDBACK ? c.roadSoft : c.surfaceMuted,
                              border: u.kind == RepairUpdateKind.ADMIN_FEEDBACK ? Border.all(color: c.road) : null,
                              borderRadius: BorderRadius.circular(Radii.sm),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  u.kind == RepairUpdateKind.STATUS_CHANGE && u.toStatus != null
                                      ? '${u.fromStatus == null ? '' : '${repairStatusLabel(u.fromStatus!)} → '}${repairStatusLabel(u.toStatus!)}'
                                      : repairUpdateKindLabel(u.kind),
                                  style: TextStyle(fontWeight: FontWeight.w500, color: c.text),
                                ),
                                Text('${u.authorName} · ${formatDate(u.createdAt)}', style: context.text.bodySmall?.copyWith(fontSize: 12)),
                                if (u.note != null) ...[
                                  const SizedBox(height: 4),
                                  Text(u.note!, style: context.text.bodyMedium?.copyWith(color: c.textSecondary)),
                                ],
                              ],
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}
