import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_error.dart';
import '../../core/format/labels.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../data/models/report.dart';
import '../../shared/widgets/maps.dart';
import '../../shared/widgets/progress_stepper.dart';
import '../../shared/widgets/report_indicators.dart';
import '../../shared/widgets/report_photo.dart';
import '../../shared/widgets/report_sections.dart';
import '../../shared/widgets/ui.dart';

/// One of the citizen's own reports: photo with detections, estimated severity, location check,
/// decision reason and repair progress (no engineer identity).
class ReportDetailScreen extends ConsumerStatefulWidget {
  const ReportDetailScreen({super.key, required this.id, this.justSubmitted = false});

  final String id;
  final bool justSubmitted;

  @override
  ConsumerState<ReportDetailScreen> createState() => _ReportDetailScreenState();
}

class _ReportDetailScreenState extends ConsumerState<ReportDetailScreen> {
  Report? _report;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant ReportDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id) _load();
  }

  Future<void> _load() async {
    setState(() {
      _report = null;
      _error = null;
    });
    try {
      final report = await ref.read(reportsApiProvider).get(widget.id);
      if (mounted) setState(() => _report = report);
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    final report = _report;
    return ContentWidth(
      maxWidth: 1024,
      child: Gap(
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: LinkText('Your reports', icon: LucideIcons.chevronLeft, onTap: () => context.go('/reports')),
          ),
          if (_error != null) AppAlert(_error!, action: LinkText('Try again', onTap: _load)),
          if (report == null && _error == null)
            Semantics(
              label: 'Loading report',
              child: const Gap(
                gap: 16,
                children: [
                  FractionallySizedBox(alignment: Alignment.centerLeft, widthFactor: 0.5, child: Skeleton(height: 32)),
                  Skeleton(height: 80, radius: Radii.lg),
                  Skeleton(height: 288, radius: Radii.lg),
                ],
              ),
            ),
          if (report != null) ...[
            if (widget.justSubmitted)
              Semantics(
                liveRegion: true,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: c.successSoft,
                    border: Border.all(color: c.successBorder),
                    borderRadius: BorderRadius.circular(Radii.sm),
                  ),
                  child: Row(
                    children: [
                      Icon(LucideIcons.circleCheck, size: 20, color: c.success),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Thank you. Your report has been submitted.',
                          style: TextStyle(fontWeight: FontWeight.w600, color: c.success),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.start,
              spacing: 12,
              runSpacing: 12,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ReportRefText(report.id),
                    Semantics(
                      header: true,
                      child: Text(reportTitle(distinctClasses(report.analysis.detections), report.analysis.status), style: context.text.headlineSmall),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${captureMethodLabel(report.captureMethod)} · submitted ${formatDate(report.createdAt)}',
                      style: TextStyle(fontSize: 14, color: c.textMuted),
                    ),
                  ],
                ),
                StatusPill(report.status),
              ],
            ),
            if (report.decisionReason != null)
              AppAlert(
                '',
                tone: report.status == ReportStatus.REJECTED ? AlertTone.error : AlertTone.info,
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: report.status == ReportStatus.REJECTED ? 'Reason your report was not accepted: ' : 'Reason for the delay: ',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(text: report.decisionReason),
                    ],
                  ),
                ),
              ),
            if (report.status == ReportStatus.COMPLETED)
              const AppAlert('The damage you reported has been repaired and confirmed. Thank you!', tone: AlertTone.success),
            AppCard(
              title: 'Progress',
              description: citizenStageText(report.status, report.repairProgress),
              child: ProgressStepper(
                status: report.status,
                repairActive: repairBegun(report.repairProgress),
                notes: {
                  0: formatDate(report.createdAt),
                  1: 'An administrator checks every report',
                  2: report.status == ReportStatus.DELAYED || report.status == ReportStatus.REJECTED ? 'See the reason above' : 'Accept, delay or not accept',
                  3: 'Scheduled, in progress, then checked',
                  4: 'Confirmed by an administrator',
                },
              ),
            ),
            TwoColumns(
              left: [
                AppCard(
                  title: 'Your photo',
                  child: Gap(
                    gap: 16,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (report.image == null)
                        Text('No photo.', style: TextStyle(color: c.textMuted))
                      else
                        ReportPhoto(image: report.image!, detections: report.analysis.detections),
                      if (report.description != null) Text(report.description!, style: TextStyle(fontSize: 14, color: c.textSecondary)),
                    ],
                  ),
                ),
              ],
              right: [
                _AnalysisCard(report: report),
                AppCard(
                  title: 'Location',
                  flush: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      LocationMap(value: report.location.point, accuracyMeters: report.location.gpsAccuracyMeters, height: 224, rounded: false),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                        child: Gap(
                          gap: 6,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                AppBadge(
                                  locationStatusLabel(report.location.verificationStatus),
                                  tone: report.location.needsReview ? BadgeTone.amber : BadgeTone.green,
                                ),
                                if (report.location.needsReview) Text('Will be checked by an administrator', style: TextStyle(fontSize: 12, color: c.warning)),
                              ],
                            ),
                            Text(locationStatusHelp(report.location.verificationStatus), style: TextStyle(fontSize: 14, color: c.textSecondary)),
                            if (report.location.exifDistanceMeters != null)
                              Text(
                                "Distance between the photo's location and the selected place: ${formatDistance(report.location.exifDistanceMeters!)}",
                                style: TextStyle(fontSize: 14, color: c.textMuted),
                              ),
                            if (report.location.gpsAccuracyMeters != null)
                              Text('GPS accuracy: about ${report.location.gpsAccuracyMeters!.round()} m', style: TextStyle(fontSize: 14, color: c.textMuted)),
                            Text('A report is never rejected automatically because of its location.', style: TextStyle(fontSize: 12, color: c.textMuted)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _AnalysisCard extends StatelessWidget {
  const _AnalysisCard({required this.report});

  final Report report;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    final a = report.analysis;
    if (a.status == AiAnalysisStatus.FAILED) {
      return const AppCard(
        title: 'Automatic analysis',
        child: AppAlert(
          'The automatic analysis was not available when you submitted this report. Your report is saved and an administrator will review the photo.',
          tone: AlertTone.info,
        ),
      );
    }
    return AppCard(
      title: 'Automatic analysis',
      actions: SeverityIndicator(level: a.estimatedSeverity, estimated: true, large: true),
      child: Gap(
        gap: 16,
        children: [
          if (a.detections.isEmpty)
            Text(
              'No damage was detected automatically. This does not mean there is no damage; an administrator will look at your photo.',
              style: TextStyle(fontSize: 14, color: c.textSecondary),
            )
          else
            DetectionList(detections: a.detections),
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: c.border),
              borderRadius: BorderRadius.circular(Radii.sm),
            ),
            child: Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                title: Text(
                  'How is severity estimated?',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.accentText),
                ),
                tilePadding: const EdgeInsets.symmetric(horizontal: 12),
                childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                shape: const Border(),
                collapsedShape: const Border(),
                children: [SeverityExplanation(status: a.status, level: a.estimatedSeverity, score: a.severityScore, detections: a.detections, citizen: true)],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
