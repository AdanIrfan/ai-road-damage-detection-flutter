import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_error.dart';
import '../../core/format/labels.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/admin.dart';
import '../../data/models/report.dart';
import '../../shared/widgets/maps.dart';
import '../../shared/widgets/report_indicators.dart';
import '../../shared/widgets/ui.dart';
import 'admin_report_table.dart';

/// Geographic overview of reports for administrators, with status and severity filters in the URL.
class AdminMapScreen extends ConsumerStatefulWidget {
  const AdminMapScreen({super.key, required this.query});

  final Map<String, String> query;

  @override
  ConsumerState<AdminMapScreen> createState() => _AdminMapScreenState();
}

class _AdminMapScreenState extends ConsumerState<AdminMapScreen> {
  MapPointsResult? _result;
  bool _loading = true;
  String? _error;
  int _request = 0;

  String get _status => widget.query['status'] ?? '';
  String get _severity => widget.query['severity'] ?? '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant AdminMapScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query['status'] != widget.query['status'] || oldWidget.query['severity'] != widget.query['severity']) _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await ref.read(adminApiProvider).map({'status': _status, 'severity': _severity});
      if (mounted && request == _request) setState(() => _result = result);
    } catch (error) {
      if (mounted && request == _request) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted && request == _request) setState(() => _loading = false);
    }
  }

  void _setFilter(String name, String value) {
    final next = {'status': _status, 'severity': _severity, name: value}..removeWhere((_, v) => v.isEmpty);
    context.replace(Uri(path: '/admin/map', queryParameters: next.isEmpty ? null : next).toString());
  }

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    final result = _result;
    final points = [
      for (final p in result?.points ?? const <AdminReportListItem>[])
        MapPoint(
          id: p.id,
          location: p.location,
          severity: p.severity.effective,
          title: reportTitle(p.damageClasses, p.analysisStatus),
          subtitle: '${reportStatusLabel(p.status)} · ${formatDate(p.createdAt)}',
          onOpen: () => context.go('/admin/reports/${p.id}'),
        ),
    ];
    final height = (MediaQuery.sizeOf(context).height * 0.7).clamp(320.0, 640.0);
    return Gap(
      children: [
        PageHeader(
          title: 'Map',
          description: result == null
              ? 'Where road damage has been reported.'
              : result.truncated
              ? 'Showing the ${result.points.length} newest of ${result.total} matching reports.'
              : '${plural(result.total, 'report')} shown.',
          actions: [
            AppSelect<String>(
              semanticLabel: 'Status',
              value: _status,
              options: [('', 'All statuses'), for (final s in ReportStatus.values) (s.name, reportStatusLabel(s))],
              onChanged: (v) => _setFilter('status', v),
            ),
            AppSelect<String>(
              semanticLabel: 'Severity',
              value: _severity,
              options: const [('', 'Any severity'), ('HIGH', 'High'), ('MEDIUM', 'Medium'), ('LOW', 'Low')],
              onChanged: (v) => _setFilter('severity', v),
            ),
          ],
        ),
        if (_error != null) AppAlert(_error!, action: LinkText('Try again', onTap: _load)),
        Opacity(
          opacity: _loading && result != null ? 0.6 : 1,
          child: Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Text('Marker size and colour show the severity. Select a marker to open the report.', style: TextStyle(fontSize: 13, color: c.textMuted)),
                      const SeverityLegend(),
                    ],
                  ),
                ),
                if (result == null)
                  Skeleton(height: height, radius: 0)
                else if (points.isEmpty)
                  const EmptyState(title: 'No reports match these filters', description: 'Change the status or severity to see more reports.')
                else
                  ReportsOverviewMap(points: points, height: height),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
