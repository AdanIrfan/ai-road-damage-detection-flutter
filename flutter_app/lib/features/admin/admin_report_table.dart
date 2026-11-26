import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format/labels.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../data/models/admin.dart';
import '../../shared/widgets/report_indicators.dart';
import '../../shared/widgets/report_photo.dart';
import '../../shared/widgets/ui.dart';

/// Reports for admins (list page, dashboard, engineer page). A table on wide screens and a card
/// list on phones; each row opens the detail page.
class AdminReportTable extends StatelessWidget {
  const AdminReportTable({super.key, required this.items, this.dimmed = false, this.showCitizen = true});

  final List<AdminReportListItem> items;
  final bool dimmed;
  final bool showCitizen;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: dimmed ? 0.6 : 1,
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 640) return _Cards(items: items);
          return _Table(items: items, showCitizen: showCitizen && constraints.maxWidth >= 768, showChecks: constraints.maxWidth >= 960);
        },
      ),
    );
  }
}

Widget _age(BuildContext context, AdminReportListItem r) => Tooltip(
  message: formatDate(r.createdAt),
  child: isOpenStatus(r.status)
      ? Text(formatAge(r.createdAt), style: monoStyle(context, size: 13, color: context.civic.textSecondary))
      : Text(formatDate(r.createdAt), style: TextStyle(fontSize: 13, color: context.civic.textSecondary)),
);

Widget _checks(BuildContext context, AdminReportListItem r) => Wrap(
  spacing: 4,
  runSpacing: 4,
  children: [
    if (r.needsReview) const AppBadge('Location to check', tone: BadgeTone.amber),
    if (r.analysisStatus.name == 'FAILED') const AppBadge('AI failed', tone: BadgeTone.red),
    if (!r.needsReview && r.analysisStatus.name != 'FAILED') Text('None', style: TextStyle(fontSize: 13, color: context.civic.textMuted)),
  ],
);

Widget _repair(BuildContext context, AdminReportListItem r) => r.repairStatus == null
    ? Text('Unassigned', style: TextStyle(fontSize: 13, color: context.civic.textMuted))
    : Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          RepairPill(status: r.repairStatus!, attempt: r.currentAttempt),
          if (r.engineer != null) ...[const SizedBox(height: 4), Text(r.engineer!.fullName, style: TextStyle(fontSize: 12, color: context.civic.textMuted))],
        ],
      );

class _Table extends StatelessWidget {
  const _Table({required this.items, required this.showCitizen, required this.showChecks});

  final List<AdminReportListItem> items;
  final bool showCitizen;
  final bool showChecks;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    Widget header(String text, {int flex = 2}) => Expanded(
      flex: flex,
      child: Text(
        text.toUpperCase(),
        style: TextStyle(fontSize: 11, letterSpacing: 0.9, fontWeight: FontWeight.w600, color: c.textMuted),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          color: c.surfaceMuted,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Row(
            children: [
              header('Report', flex: 4),
              if (showCitizen) header('Citizen'),
              header('Status'),
              header('Severity', flex: 3),
              header('Age'),
              if (showChecks) header('Checks', flex: 3),
              header('Repair', flex: 3),
            ],
          ),
        ),
        for (final r in items)
          Material(
            color: c.surface,
            child: InkWell(
              onTap: () => context.go('/admin/reports/${r.id}'),
              hoverColor: c.surfaceMuted,
              child: Container(
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: c.border)),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Row(
                  children: [
                    Expanded(
                      flex: 4,
                      child: Row(
                        children: [
                          ReportThumb(image: r.image, size: 44),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(reportTitle(r.damageClasses, r.analysisStatus), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                ReportRefText(r.id),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (showCitizen)
                      Expanded(
                        flex: 2,
                        child: Text(
                          r.citizen.fullName,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 13, color: c.textSecondary),
                        ),
                      ),
                    Expanded(
                      flex: 2,
                      child: Align(alignment: Alignment.centerLeft, child: StatusPill(r.status)),
                    ),
                    Expanded(
                      flex: 3,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: SeverityIndicator(level: r.severity.effective, estimated: r.severity.admin == null),
                      ),
                    ),
                    Expanded(flex: 2, child: _age(context, r)),
                    if (showChecks) Expanded(flex: 3, child: _checks(context, r)),
                    Expanded(flex: 3, child: _repair(context, r)),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Cards extends StatelessWidget {
  const _Cards({required this.items});

  final List<AdminReportListItem> items;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < items.length; i++)
          Material(
            color: c.surface,
            child: InkWell(
              onTap: () => context.go('/admin/reports/${items[i].id}'),
              child: Container(
                decoration: BoxDecoration(
                  border: i == 0 ? null : Border(top: BorderSide(color: c.border)),
                ),
                padding: const EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ReportThumb(image: items[i].image, size: 56),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  reportTitle(items[i].damageClasses, items[i].analysisStatus),
                                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                                ),
                              ),
                              const SizedBox(width: 8),
                              _age(context, items[i]),
                            ],
                          ),
                          Text('${reportRef(items[i].id)} · ${items[i].citizen.fullName}', style: TextStyle(fontSize: 12, color: c.textMuted)),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              StatusPill(items[i].status),
                              SeverityIndicator(level: items[i].severity.effective, estimated: items[i].severity.admin == null),
                              if (items[i].repairStatus != null) RepairPill(status: items[i].repairStatus!, attempt: items[i].currentAttempt),
                            ],
                          ),
                          if (items[i].needsReview || items[i].analysisStatus.name == 'FAILED') ...[const SizedBox(height: 6), _checks(context, items[i])],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The white rounded panel that holds lists and tables.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: context.civic.surface,
      border: Border.all(color: context.civic.border),
      borderRadius: BorderRadius.circular(Radii.lg),
    ),
    child: child,
  );
}
