import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_error.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/format/labels.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../data/models/engineer.dart';
import '../../data/models/user.dart';
import '../../shared/widgets/maps.dart';
import '../../shared/widgets/report_indicators.dart';
import '../../shared/widgets/ui.dart';
import '../admin/admin_report_table.dart' show Panel;
import 'engineer_job_list.dart';

enum _View { list, map }

/// The engineer's own open jobs (newest assignment first) with summary counts.
class EngineerDashboardScreen extends ConsumerStatefulWidget {
  const EngineerDashboardScreen({super.key});

  @override
  ConsumerState<EngineerDashboardScreen> createState() => _EngineerDashboardScreenState();
}

class _EngineerDashboardScreenState extends ConsumerState<EngineerDashboardScreen> {
  int _page = 1;
  _View _view = _View.list;
  Paginated<EngineerJobListItem>? _jobs;
  EngineerSummary? _summary;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = ref.read(engineerApiProvider);
      final results = await Future.wait([api.list('active', _page), api.summary()]);
      if (!mounted) return;
      setState(() {
        _jobs = results[0] as Paginated<EngineerJobListItem>;
        _summary = results[1] as EngineerSummary;
      });
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    final user = ref.watch(currentUserProvider);
    final summary = _summary;
    final jobs = _jobs;
    final stats = summary == null
        ? null
        : [
            ('To do or working', summary.active),
            ('Needs more work', summary.needsMoreWork),
            ('Awaiting check', summary.awaitingConfirmation),
            ('Completed', summary.completed),
          ];

    return ContentWidth(
      maxWidth: 768,
      child: Gap(
        children: [
          // Ink summary band: the engineer's workload at a glance.
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(color: Palette.ink900, borderRadius: BorderRadius.circular(Radii.xl)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: const Text(
                    'My jobs',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: Palette.white),
                  ),
                ),
                const SizedBox(height: 2),
                Text('${user.fullName} · ${roleLabel(user.role)}', style: const TextStyle(fontSize: 13, color: Palette.inkOnDark)),
                const SizedBox(height: 16),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = constraints.maxWidth >= 560 ? 4 : 2;
                    final w = (constraints.maxWidth - (columns - 1) * 8) / columns;
                    return Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (var i = 0; i < 4; i++)
                          SizedBox(
                            width: w,
                            child: Container(
                              height: 68,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(color: Palette.ink800, borderRadius: BorderRadius.circular(Radii.md)),
                              child: stats == null
                                  ? null
                                  : Semantics(
                                      label: '${stats[i].$1}: ${stats[i].$2}',
                                      excludeSemantics: true,
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${stats[i].$2}',
                                            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: Palette.white, height: 1.1),
                                          ),
                                          const Spacer(),
                                          Text(stats[i].$1, style: const TextStyle(fontSize: 11, color: Palette.inkOnDark, height: 1.1)),
                                        ],
                                      ),
                                    ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
          if (_error != null) AppAlert(_error!, action: LinkText('Try again', onTap: _load)),
          if (summary != null && summary.needsMoreWork > 0)
            AppAlert(
              'An administrator asked for more work on ${summary.needsMoreWork == 1 ? 'a job' : '${summary.needsMoreWork} jobs'}. Open it to read the note and reopen the repair.',
              tone: AlertTone.info,
            ),
          if (jobs != null && jobs.items.isNotEmpty)
            Align(
              alignment: Alignment.centerRight,
              child: SegmentedToggle<_View>(
                value: _view,
                options: const [(_View.list, 'List', LucideIcons.list), (_View.map, 'Map', LucideIcons.map)],
                onChanged: (v) => setState(() => _view = v),
              ),
            ),
          if (_loading && jobs == null)
            const Panel(
              child: Padding(padding: EdgeInsets.all(20), child: SkeletonList(rows: 3)),
            )
          else if (jobs != null && jobs.items.isEmpty)
            const Panel(
              child: EmptyState(
                icon: LucideIcons.briefcase,
                title: 'No assigned jobs right now',
                description: 'New jobs appear here as soon as an administrator assigns them to you.',
              ),
            )
          else if (jobs != null && _view == _View.map)
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        Text('Only jobs assigned to you are shown. Select a marker to open the job.', style: TextStyle(fontSize: 13, color: c.textSecondary)),
                        const SeverityLegend(),
                      ],
                    ),
                  ),
                  ReportsOverviewMap(
                    height: 416,
                    points: [
                      for (final job in jobs.items)
                        MapPoint(
                          id: job.id,
                          location: job.location,
                          severity: job.severity,
                          title: jobTitle(job.damageClasses),
                          subtitle: job.repairStatus == null
                              ? 'Assigned'
                              : '${repairStatusLabel(job.repairStatus!)}${job.needsMoreWork ? ' · needs more work' : ''}',
                          onOpen: () => context.go('/engineer/jobs/${job.id}'),
                        ),
                    ],
                  ),
                ],
              ),
            )
          else if (jobs != null)
            Opacity(
              opacity: _loading ? 0.6 : 1,
              child: EngineerJobList(jobs: jobs.items),
            ),
          if (jobs != null)
            PaginationBar(
              page: jobs.page,
              pageSize: jobs.pageSize,
              total: jobs.total,
              noun: 'job',
              loading: _loading,
              onPage: (p) {
                _page = p;
                _load();
              },
            ),
        ],
      ),
    );
  }
}
