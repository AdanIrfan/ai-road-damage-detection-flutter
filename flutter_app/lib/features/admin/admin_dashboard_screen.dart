import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_error.dart';
import '../../core/format/labels.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../data/models/admin.dart';
import '../../data/models/report.dart';
import '../../shared/widgets/maps.dart';
import '../../shared/widgets/report_indicators.dart';
import '../../shared/widgets/ui.dart';
import 'admin_report_table.dart';
import 'ai_status_pill.dart';

const _severityOrder = <SeverityLevel?>[SeverityLevel.HIGH, SeverityLevel.MEDIUM, SeverityLevel.LOW, null];

Color _severityBar(SeverityLevel? s) => s == null ? Palette.ink300 : severityColor(s);

/// Operations dashboard: pipeline counts, open reports on a map, items needing attention,
/// severity distribution and recent reports.
class AdminDashboardScreen extends ConsumerStatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  ConsumerState<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends ConsumerState<AdminDashboardScreen> {
  AdminDashboard? _data;
  List<AdminReportListItem>? _points;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    final api = ref.read(adminApiProvider);
    unawaited(
      api.dashboard().then(
        (d) {
          if (mounted) setState(() => _data = d);
        },
        onError: (Object e) {
          if (mounted) setState(() => _error = errorMessage(e));
        },
      ),
    );
    // The map is secondary: if it fails, the rest of the dashboard still works.
    unawaited(
      api
          .map(const {})
          .then(
            (m) {
              if (mounted) setState(() => _points = m.points);
            },
            onError: (Object _) {
              if (mounted) setState(() => _points = const []);
            },
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    if (_error != null) return AppAlert(_error!, action: LinkText('Try again', onTap: _load));
    final data = _data;
    if (data == null) {
      return Semantics(
        label: 'Loading dashboard',
        child: const Gap(
          gap: 24,
          children: [
            FractionallySizedBox(alignment: Alignment.centerLeft, widthFactor: 0.4, child: Skeleton(height: 36)),
            Skeleton(height: 144, radius: Radii.lg),
            Skeleton(height: 320, radius: Radii.lg),
          ],
        ),
      );
    }
    final q = data.queues;
    final stages = [
      ('New, to review', q.awaitingReview, '/admin/reports?status=SUBMITTED&sort=oldest', Palette.cobalt600),
      ('Under review', q.underReview, '/admin/reports?status=UNDER_REVIEW&sort=oldest', Palette.statusViolet),
      ('Delayed', q.delayed, '/admin/reports?status=DELAYED&sort=oldest', Palette.ink400),
      ('To assign', q.awaitingAssignment, '/admin/reports?status=ACCEPTED&assignment=unassigned&sort=oldest', Palette.sevMedium),
      ('Repair in progress', q.inProgress, '/admin/reports?status=ACCEPTED&assignment=assigned', Palette.statusTeal),
      ('Awaiting confirmation', q.awaitingConfirmation, '/admin/reports?status=ACCEPTED&repairStatus=COMPLETED', Palette.sevLow),
    ];
    final attention = [
      (
        q.awaitingConfirmation,
        'Repairs awaiting confirmation',
        'The engineer marked the repair completed',
        'Check',
        '/admin/reports?status=ACCEPTED&repairStatus=COMPLETED',
      ),
      (
        q.locationFlagged,
        'Locations to check',
        'Photo location differs, is missing, or GPS accuracy was poor',
        'Show',
        '/admin/reports?needsLocationReview=true',
      ),
      (q.aiFailed, 'Automatic analysis failed', 'Saved without detections; review the photo manually', 'Show', '/admin/reports?aiStatus=FAILED'),
      (
        q.jobsOnDeactivatedEngineers,
        'Jobs on deactivated engineers',
        'These reports need to be reassigned',
        'Show',
        '/admin/reports?status=ACCEPTED&assignment=assigned',
      ),
    ].where((a) => a.$1 > 0).toList();
    final open = [
      ReportStatus.SUBMITTED,
      ReportStatus.UNDER_REVIEW,
      ReportStatus.ACCEPTED,
      ReportStatus.DELAYED,
    ].fold<int>(0, (s, k) => s + (data.byStatus[k] ?? 0));
    final severityTotal = _severityOrder.fold<int>(0, (s, k) => s + (data.bySeverity[k] ?? 0));
    final mapPoints = [
      for (final p in _points ?? const <AdminReportListItem>[])
        if (isOpenStatus(p.status))
          MapPoint(
            id: p.id,
            location: p.location,
            severity: p.severity.effective,
            title: reportTitle(p.damageClasses, p.analysisStatus),
            subtitle: '${reportStatusLabel(p.status)} · ${formatDate(p.createdAt)}',
            onOpen: () => context.go('/admin/reports/${p.id}'),
          ),
    ];
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.lg;

    final mapCard = Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                Text('Open reports by location', style: context.text.titleMedium),
                Wrap(
                  spacing: 16,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const SeverityLegend(),
                    LinkText('Full map', size: 13, onTap: () => context.go('/admin/map')),
                  ],
                ),
              ],
            ),
          ),
          if (_points == null)
            const Skeleton(height: 352, radius: 0)
          else if (mapPoints.isEmpty)
            const EmptyState(title: 'No open reports to show', description: 'Reports appear on the map as soon as citizens submit them.')
          else
            ReportsOverviewMap(points: mapPoints, height: 352),
        ],
      ),
    );

    final attentionCard = AppCard(
      title: 'Needs attention',
      child: attention.isEmpty
          ? Row(
              children: [
                Icon(LucideIcons.circleCheck, size: 16, color: c.success),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('Nothing needs your attention right now.', style: TextStyle(fontSize: 14, color: c.textSecondary)),
                ),
              ],
            )
          : Column(
              children: [
                for (var i = 0; i < attention.length; i++)
                  InkWell(
                    onTap: () => context.go(attention[i].$5),
                    child: Container(
                      decoration: BoxDecoration(
                        border: i == 0 ? null : Border(top: BorderSide(color: c.border)),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 32,
                            child: Text('${attention[i].$1}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(attention[i].$2, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                                Text(attention[i].$3, style: TextStyle(fontSize: 12, color: c.textMuted)),
                              ],
                            ),
                          ),
                          Text(
                            attention[i].$4,
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.accentText),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );

    final severityCard = AppCard(
      title: 'Severity of all reports',
      description: 'Admin correction where set, otherwise the automatic estimate',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (severityTotal > 0)
            Semantics(
              label: _severityOrder.map((l) => '${l == null ? 'Not estimated' : severityLabel(l)} ${data.bySeverity[l]}').join(', '),
              excludeSemantics: true,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(Radii.pill),
                child: SizedBox(
                  height: 14,
                  child: Row(
                    children: [
                      for (final l in _severityOrder.where((l) => (data.bySeverity[l] ?? 0) > 0)) ...[
                        Expanded(
                          flex: data.bySeverity[l]!,
                          child: Container(color: _severityBar(l)),
                        ),
                        const SizedBox(width: 2),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final w = (constraints.maxWidth - 16) / 2;
              return Wrap(
                spacing: 16,
                runSpacing: 8,
                children: [
                  for (final l in _severityOrder)
                    SizedBox(
                      width: w,
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(color: _severityBar(l), borderRadius: BorderRadius.circular(2)),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(l == null ? 'Not estimated' : severityLabel(l), style: TextStyle(fontSize: 13, color: c.textSecondary)),
                          ),
                          Text('${data.bySeverity[l]}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );

    return Gap(
      gap: 24,
      children: [
        PageHeader(
          title: 'Operations dashboard',
          description: '${plural(open, 'open report')} of ${data.total} · ${plural(data.activeEngineers, 'active engineer')}',
          actions: [
            AppButton(label: 'All reports', variant: ButtonVariant.secondary, onPressed: () => context.go('/admin/reports')),
            AppButton(label: 'Open analytics', onPressed: () => context.go('/admin/analytics')),
          ],
        ),
        if (!wide) const Align(alignment: Alignment.centerLeft, child: AiStatusPill()),
        AppCard(
          title: 'PIPELINE',
          actions: Text('Select a stage to open its queue', style: TextStyle(fontSize: 12, color: c.textMuted)),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 1100 ? 6 : (constraints.maxWidth >= 600 ? 3 : 2);
              final w = (constraints.maxWidth - (columns - 1) * 10) / columns;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final (label, value, to, dot) in stages)
                    SizedBox(
                      width: w,
                      child: Material(
                        color: c.surfaceMuted,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(Radii.md),
                          side: BorderSide(color: c.border),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => context.go(to),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        label,
                                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: c.textMuted),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text('$value', style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700, height: 1.2)),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 2, child: mapCard),
              const SizedBox(width: 24),
              Expanded(child: Gap(gap: 24, children: [attentionCard, severityCard])),
            ],
          )
        else ...[
          mapCard,
          attentionCard,
          severityCard,
        ],
        AppCard(
          title: 'Recent reports',
          flush: true,
          actions: LinkText('All reports', size: 13, onTap: () => context.go('/admin/reports')),
          child: data.recent.isEmpty
              ? const EmptyState(title: 'No reports yet', description: 'New reports from citizens will be listed here.')
              : AdminReportTable(items: data.recent),
        ),
      ],
    );
  }
}
