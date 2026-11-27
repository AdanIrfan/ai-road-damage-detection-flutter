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
import '../../data/models/user.dart';
import '../../shared/widgets/maps.dart';
import '../../shared/widgets/progress_stepper.dart';
import '../../shared/widgets/report_indicators.dart';
import '../../shared/widgets/report_photo.dart';
import '../../shared/widgets/ui.dart';

const _pageSize = 10;

/// The map shows the newest reports up to the list endpoint's maximum page size.
const _mapPageSize = 50;

enum _View { list, map }

/// The citizen's own reports with status counts, a List/Map switch and pagination.
class CitizenDashboardScreen extends ConsumerStatefulWidget {
  const CitizenDashboardScreen({super.key});

  @override
  ConsumerState<CitizenDashboardScreen> createState() => _CitizenDashboardScreenState();
}

class _CitizenDashboardScreenState extends ConsumerState<CitizenDashboardScreen> {
  int _page = 1;
  ReportStatus? _status;
  String _sort = 'newest';
  _View _view = _View.list;
  Paginated<ReportListItem>? _result;
  ReportSummary? _summary;
  bool _loading = true;
  String? _error;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = ref.read(reportsApiProvider);
      final map = _view == _View.map;
      final results = await Future.wait([
        api.list(page: map ? 1 : _page, pageSize: map ? _mapPageSize : _pageSize, status: _status, sort: _sort),
        api.summary(),
      ]);
      if (!mounted || request != _request) return;
      setState(() {
        _result = results[0] as Paginated<ReportListItem>;
        _summary = results[1] as ReportSummary;
      });
    } catch (error) {
      if (mounted && request == _request) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted && request == _request) setState(() => _loading = false);
    }
  }

  void _update(VoidCallback change) {
    setState(change);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    final summary = _summary;
    final chips = <(String, ReportStatus?, int?)>[
      ('All', null, summary?.total),
      for (final s in ReportStatus.values) (reportStatusLabel(s), s, summary?.byStatus[s]),
    ].where((chip) => chip.$2 == null || chip.$3 == null || chip.$3! > 0 || chip.$2 == _status);

    final result = _result;
    Widget body;
    if (_loading && result == null) {
      body = _panel(context, const Padding(padding: EdgeInsets.all(20), child: SkeletonList(rows: 4)));
    } else if (result != null && result.items.isEmpty) {
      body = _panel(
        context,
        _status == null
            ? EmptyState(
                icon: LucideIcons.fileText,
                title: 'No reports yet',
                description: 'When you report road damage it appears here, and you can follow it until it is repaired.',
                action: AppButton(label: 'Report road damage', onPressed: () => context.go('/reports/new')),
              )
            : const EmptyState(title: 'No reports with this status', description: 'Choose another status to see your other reports.'),
      );
    } else if (result != null && _view == _View.map) {
      body = _panel(
        context,
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 8,
                runSpacing: 8,
                children: [
                  Text(
                    result.total > result.items.length
                        ? 'Showing your ${result.items.length} newest of ${result.total} reports.'
                        : 'Only your own reports are shown.',
                    style: TextStyle(fontSize: 14, color: c.textSecondary),
                  ),
                  const SeverityLegend(),
                ],
              ),
            ),
            ReportsOverviewMap(
              height: 416,
              points: [
                for (final r in result.items)
                  MapPoint(
                    id: r.id,
                    location: r.location,
                    severity: r.estimatedSeverity,
                    title: reportTitle(r.damageClasses, r.analysisStatus),
                    subtitle: '${reportStatusLabel(r.status)} · ${formatDate(r.createdAt)}',
                    onOpen: () => context.go('/reports/${r.id}'),
                  ),
              ],
            ),
          ],
        ),
      );
    } else if (result != null) {
      body = Opacity(
        opacity: _loading ? 0.6 : 1,
        child: Gap(gap: 10, children: [for (final r in result.items) _ReportCard(report: r)]),
      );
    } else {
      // The first load failed: the error alert above explains it and offers "Try again".
      body = const SizedBox.shrink();
    }

    return ContentWidth(
      maxWidth: 896,
      child: Gap(
        children: [
          PageHeader(
            title: 'Your reports',
            description: summary == null
                ? 'Road damage you have reported and its progress.'
                : '${plural(summary.total, 'report')} · ${summary.byStatus[ReportStatus.ACCEPTED]} accepted · ${summary.byStatus[ReportStatus.COMPLETED]} repaired',
            actions: [AppButton(label: 'Report road damage', icon: LucideIcons.plus, size: ButtonSize.lg, onPressed: () => context.go('/reports/new'))],
          ),
          if (_error != null) AppAlert(_error!, action: LinkText('Try again', onTap: _load)),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 12,
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final (label, status, count) in chips)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterPill(
                          label: label,
                          count: count,
                          selected: _status == status,
                          onTap: () => _update(() {
                            _status = status;
                            _page = 1;
                          }),
                        ),
                      ),
                  ],
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  AppSelect<String>(
                    semanticLabel: 'Sort',
                    value: _sort,
                    options: const [('newest', 'Newest first'), ('oldest', 'Oldest first')],
                    onChanged: (v) => _update(() {
                      _sort = v;
                      _page = 1;
                    }),
                  ),
                  SegmentedToggle<_View>(
                    value: _view,
                    options: const [(_View.list, 'List', LucideIcons.list), (_View.map, 'Map', LucideIcons.map)],
                    onChanged: (v) => _update(() => _view = v),
                  ),
                ],
              ),
            ],
          ),
          body,
          if (_view == _View.list && result != null)
            PaginationBar(
              page: result.page,
              pageSize: result.pageSize,
              total: result.total,
              noun: 'report',
              loading: _loading,
              onPage: (p) => _update(() => _page = p),
            ),
        ],
      ),
    );
  }

  Widget _panel(BuildContext context, Widget child) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: context.civic.surface,
      border: Border.all(color: context.civic.border),
      borderRadius: BorderRadius.circular(Radii.lg),
    ),
    child: child,
  );
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({required this.report});

  final ReportListItem report;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    final r = report;
    final stageColor = r.status == ReportStatus.REJECTED ? c.textMuted : (r.status == ReportStatus.COMPLETED ? c.text : c.accentText);
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.lg),
        side: BorderSide(color: c.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.go('/reports/${r.id}'),
        child: Padding(
          padding: EdgeInsets.all(MediaQuery.sizeOf(context).width >= Breakpoints.sm ? 16 : 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ReportThumb(image: r.image, size: 64),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(reportTitle(r.damageClasses, r.analysisStatus), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                            ),
                            const SizedBox(width: 8),
                            ReportRefText(r.id),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${formatDate(r.createdAt)} · ${captureMethodLabel(r.captureMethod)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: c.textMuted),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 12,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            SeverityIndicator(level: r.estimatedSeverity, estimated: true),
                            StatusPill(r.status),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ProgressBar(status: r.status, repairActive: repairBegun(r.repairProgress)),
              const SizedBox(height: 6),
              Text(
                citizenStageText(r.status, r.repairProgress),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: stageColor),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
