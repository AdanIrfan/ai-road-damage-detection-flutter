import 'dart:convert';
import 'dart:typed_data';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_error.dart';
import '../../core/format/labels.dart';
import '../../core/platform/file_export.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../data/models/analytics.dart';
import '../../data/models/report.dart';
import '../../data/models/user.dart';
import '../../shared/widgets/toast.dart';
import '../../shared/widgets/ui.dart';
import 'analytics_csv.dart';

/// Civic Ink chart colours (same meaning of colour as the rest of the UI).
abstract final class _ChartColors {
  static const blue = Color(0xFF2F5BEA);
  static const sky = Color(0xFF0E7490);
  static const green = Color(0xFF0F766E);
  static const amber = Color(0xFFE8A317);
  static const red = Color(0xFFB42318);
  static const slate = Color(0xFF8C96A3);
  static const violet = Color(0xFF6D4AD6);
}

const _statusColor = {
  ReportStatus.SUBMITTED: _ChartColors.sky,
  ReportStatus.UNDER_REVIEW: _ChartColors.violet,
  ReportStatus.ACCEPTED: _ChartColors.blue,
  ReportStatus.DELAYED: _ChartColors.amber,
  ReportStatus.REJECTED: _ChartColors.red,
  ReportStatus.COMPLETED: _ChartColors.green,
};

Color _severityColor(SeverityLevel? s) => switch (s) {
  SeverityLevel.HIGH => _ChartColors.red,
  SeverityLevel.MEDIUM => _ChartColors.amber,
  SeverityLevel.LOW => _ChartColors.green,
  null => _ChartColors.slate,
};

/// Period presets: inclusive UTC ranges ending today. "All time" sends no dates.
const analyticsPresets = <(String, String, int?)>[
  ('7d', 'Last 7 days', 7),
  ('30d', 'Last 30 days', 30),
  ('90d', 'Last 90 days', 90),
  ('365d', 'Last 12 months', 365),
  ('all', 'All time', null),
];

String _isoDay(DateTime d) => d.toUtc().toIso8601String().substring(0, 10);

/// The date range a preset stands for (UTC, inclusive).
(String?, String?) presetRange(int? days, {DateTime? now}) {
  if (days == null) return (null, null);
  final today = (now ?? DateTime.now()).toUtc();
  return (_isoDay(today.subtract(Duration(days: days - 1))), _isoDay(today));
}

/// Admin analytics: every number is computed by the backend from real reports in PostgreSQL.
/// All charts use the same submission-date range; severity is the effective severity. Period and
/// grouping live in the URL (bookmarkable), like the React page.
class AdminAnalyticsScreen extends ConsumerStatefulWidget {
  const AdminAnalyticsScreen({super.key, required this.query});

  final Map<String, String> query;

  @override
  ConsumerState<AdminAnalyticsScreen> createState() => _AdminAnalyticsScreenState();
}

class _AdminAnalyticsScreenState extends ConsumerState<AdminAnalyticsScreen> {
  AdminAnalytics? _data;
  bool _loading = true;
  String? _error;
  int _request = 0;

  String get _preset => widget.query['range'] ?? '30d';
  bool get _custom => _preset == 'custom';
  String get _granularity => widget.query['granularity'] ?? '';

  (String?, String?) get _range {
    if (_custom) return (widget.query['from'], widget.query['to']);
    // Look up the preset first: "All time" has days = null, which must not fall back to a default.
    final preset = analyticsPresets.where((p) => p.$1 == _preset).firstOrNull ?? analyticsPresets[1];
    return presetRange(preset.$3);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant AdminAnalyticsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query.toString() != widget.query.toString()) _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    final (from, to) = _range;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await ref
          .read(adminApiProvider)
          .analytics(from: from, to: to, granularity: _granularity.isEmpty ? null : AnalyticsGranularity.values.byName(_granularity));
      if (mounted && request == _request) setState(() => _data = data);
    } catch (error) {
      if (mounted && request == _request) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted && request == _request) setState(() => _loading = false);
    }
  }

  void _update(Map<String, String?> changes) {
    final next = Map<String, String>.from(widget.query);
    changes.forEach((k, v) => v == null || v.isEmpty ? next.remove(k) : next[k] = v);
    context.replace(Uri(path: '/admin/analytics', queryParameters: next.isEmpty ? null : next).toString());
  }

  Future<void> _pickDate(String name) async {
    final current = DateTime.tryParse(widget.query[name] ?? '');
    final picked = await showDatePicker(
      context: context,
      initialDate: current ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) {
      _update({name: '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}'});
    }
  }

  Future<void> _export(AdminAnalytics data) async {
    try {
      await exportFile(fileName: analyticsCsvFileName(data), mimeType: 'text/csv;charset=utf-8', bytes: Uint8List.fromList(utf8.encode(analyticsCsv(data))));
    } catch (_) {
      Toast.error('The CSV file could not be exported on this device.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final (from, to) = _range;
    final data = _data;
    return Gap(
      gap: 24,
      children: [
        PageHeader(
          title: 'Analytics',
          description:
              'Based on the reports stored in the system, by submission date (UTC). Severity is the estimated severity, or the admin\'s correction where set.',
          actions: [
            AppButton(label: 'Export CSV', icon: LucideIcons.download, variant: ButtonVariant.secondary, onPressed: data == null ? null : () => _export(data)),
          ],
        ),
        AppCard(
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              AppSelect<String>(
                label: 'Period',
                value: _preset,
                options: [for (final p in analyticsPresets) (p.$1, p.$2), ('custom', 'Custom dates')],
                onChanged: (v) => _update(v == 'custom' ? {'range': v, 'from': from, 'to': to} : {'range': v, 'from': null, 'to': null}),
              ),
              if (_custom) ...[
                _DateField(label: 'From', value: widget.query['from'], onTap: () => _pickDate('from')),
                _DateField(label: 'To', value: widget.query['to'], onTap: () => _pickDate('to')),
              ],
              AppSelect<String>(
                label: 'Group by',
                value: _granularity,
                options: const [('', 'Automatic'), ('day', 'Day'), ('week', 'Week'), ('month', 'Month')],
                onChanged: (v) => _update({'granularity': v}),
              ),
              if (_loading && data != null) const Padding(padding: EdgeInsets.only(bottom: 8), child: Spinner(size: 20)),
            ],
          ),
        ),
        if (_error != null) AppAlert(_error!, action: LinkText('Try again', onTap: _load)),
        if (data == null && _loading)
          Semantics(
            label: 'Loading analytics',
            child: const Gap(
              children: [
                Skeleton(height: 96, radius: Radii.lg),
                Skeleton(height: 288, radius: Radii.lg),
              ],
            ),
          )
        else if (data != null)
          _AnalyticsCharts(data: data),
      ],
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({required this.label, required this.value, required this.onTap});

  final String label;
  final String? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        label,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: context.civic.textSecondary),
      ),
      const SizedBox(height: 4),
      AppButton(label: value ?? 'Choose date', icon: LucideIcons.calendar, variant: ButtonVariant.secondary, onPressed: onTap),
    ],
  );
}

class _AnalyticsCharts extends StatelessWidget {
  const _AnalyticsCharts({required this.data});

  final AdminAnalytics data;

  String _formatPeriod(String period) {
    final date = DateTime.parse('${period}T00:00:00Z');
    return data.granularity == AnalyticsGranularity.month ? DateFormat.yMMM().format(date) : DateFormat.MMMd().format(date);
  }

  @override
  Widget build(BuildContext context) {
    final empty = data.total == 0;
    final rp = data.repairProgress;
    final repairRows = [
      ('Not assigned', rp.unassigned, _ChartColors.slate),
      ('Pending', rp.pending, _ChartColors.sky),
      ('Working', rp.working, _ChartColors.blue),
      ('Awaiting confirmation', rp.awaitingConfirmation, _ChartColors.amber),
      ('Completed', rp.completed, _ChartColors.green),
    ];
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.lg;

    final stats = [
      ('Reports', data.total, null),
      ('High severity', data.bySeverity[SeverityLevel.HIGH] ?? 0, null),
      ('Location to check', data.locationNeedsReview, '/admin/reports?needsLocationReview=true'),
      ('Repairs in progress', rp.pending + rp.working, null),
      ('Awaiting confirmation', rp.awaitingConfirmation, '/admin/reports?status=ACCEPTED&repairStatus=COMPLETED'),
      ('Repairs completed', rp.completed, null),
    ];

    final pairs = [
      _ChartCard(
        title: 'By status',
        empty: empty,
        child: SimpleBars(
          rows: [
            for (final s in analyticsStatusOrder) BarRow(reportStatusLabel(s), [BarPart(data.byStatus[s] ?? 0, _statusColor[s]!)]),
          ],
        ),
      ),
      _ChartCard(
        title: 'By estimated severity',
        description: 'Admin-corrected severity where set, otherwise the automatic estimate.',
        empty: empty,
        child: SimpleBars(
          rows: [
            for (final s in analyticsSeverityOrder) BarRow(severityName(s), [BarPart(data.bySeverity[s] ?? 0, _severityColor(s))]),
          ],
        ),
      ),
      _ChartCard(
        title: 'Damage types detected',
        description:
            'Reports with at least one detection of each type (a report can count for several types). '
            '${data.noDetections} with no damage detected, ${data.aiFailed} not analysed.',
        empty: data.byClass.isEmpty,
        emptyText: 'No damage was detected automatically in this period.',
        child: SimpleBars(
          rows: [
            for (final c in data.byClass) BarRow(damageClassLabel(c.className), [BarPart(c.reports, _ChartColors.violet)]),
          ],
        ),
      ),
      _ChartCard(
        title: 'Repair progress',
        description: 'Accepted and completed reports, by the state of their current repair.',
        empty: rp.total == 0,
        emptyText: 'No accepted reports in this period.',
        child: SimpleBars(
          rows: [
            for (final (l, v, col) in repairRows) BarRow(l, [BarPart(v, col)]),
          ],
        ),
      ),
    ];

    return Gap(
      gap: 24,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 1100 ? 6 : (constraints.maxWidth >= 700 ? 3 : 2);
            final w = (constraints.maxWidth - (columns - 1) * 12) / columns;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final (label, value, to) in stats)
                  SizedBox(
                    width: w,
                    child: _Stat(label: label, value: value, to: to),
                  ),
              ],
            );
          },
        ),
        AppCard(
          title: 'Turnaround',
          description: 'Time from submission, for reports submitted in this period. Each report counts once per measure (its first review, first decision and completion).',
          child: LayoutBuilder(
            builder: (context, constraints) {
              final items = [
                _Turnaround(label: 'To review started', stat: data.toReview),
                _Turnaround(label: 'To first decision', stat: data.toDecision),
                _Turnaround(label: 'To confirmed repair', stat: data.toCompletion),
              ];
              if (constraints.maxWidth >= 600) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < items.length; i++) ...[if (i > 0) const SizedBox(width: 12), Expanded(child: items[i])],
                  ],
                );
              }
              return Gap(gap: 12, children: items);
            },
          ),
        ),
        _ChartCard(
          title: 'Reports submitted',
          description: 'Per ${data.granularity.name}.',
          empty: empty,
          child: _OverTimeChart(points: [for (final p in data.overTime) (_formatPeriod(p.period), p.count)]),
        ),
        if (wide)
          Gap(
            gap: 24,
            children: [
              for (var i = 0; i < pairs.length; i += 2)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: pairs[i]),
                    const SizedBox(width: 24),
                    Expanded(child: pairs[i + 1]),
                  ],
                ),
            ],
          )
        else
          ...pairs,
        _ChartCard(
          title: 'Engineer workload',
          description: 'Reports in this period by their current engineer. Reassignments and repeated repair attempts are not counted twice.',
          empty: data.engineerWorkload.isEmpty,
          emptyText: 'There are no engineers yet.',
          child: SimpleBars(
            legend: const [('Open', _ChartColors.blue), ('Awaiting confirmation', _ChartColors.amber), ('Completed', _ChartColors.green)],
            rows: [
              for (final w in data.engineerWorkload)
                BarRow(w.status == AccountStatus.ACTIVE ? w.fullName : '${w.fullName} (deactivated)', [
                  BarPart(w.open, _ChartColors.blue, 'Open'),
                  BarPart(w.awaitingConfirmation, _ChartColors.amber, 'Awaiting confirmation'),
                  BarPart(w.completed, _ChartColors.green, 'Completed'),
                ]),
            ],
          ),
        ),
        _ChartCard(
          title: 'Location verification',
          description: 'Gallery uploads are compared with the photo\'s EXIF location; live-camera reports use device GPS. Flagged reports are never rejected automatically.',
          empty: empty,
          child: SimpleBars(
            legend: const [('No review needed', _ChartColors.green), ('Needs review', _ChartColors.amber)],
            rows: [
              for (final l in data.locationRows.where((l) => l.reports > 0 || l.status != LocationVerificationStatus.NOT_CHECKED))
                BarRow(locationStatusLabel(l.status), [
                  BarPart(l.reports - l.needsReview, _ChartColors.green, 'No review needed'),
                  BarPart(l.needsReview, _ChartColors.amber, 'Needs review'),
                ]),
            ],
          ),
        ),
      ],
    );
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({required this.title, this.description, required this.empty, this.emptyText = 'No reports in this period.', required this.child});

  final String title;
  final String? description;
  final bool empty;
  final String emptyText;
  final Widget child;

  @override
  Widget build(BuildContext context) => AppCard(
    title: title,
    description: description,
    child: empty
        ? Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Text(
              emptyText,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: context.civic.textMuted),
            ),
          )
        : child,
  );
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, this.to});

  final String label;
  final int value;
  final String? to;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.lg),
        side: BorderSide(color: c.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: to == null ? null : () => context.go(to!),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: c.textMuted),
              ),
              const SizedBox(height: 4),
              Text('$value', style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700, height: 1.2)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Turnaround extends StatelessWidget {
  const _Turnaround({required this.label, required this.stat});

  final String label;
  final TurnaroundStat stat;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: c.surfaceMuted,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(Radii.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: c.textMuted),
          ),
          const SizedBox(height: 4),
          if (stat.medianHours == null)
            Text('No reports reached this point yet', style: TextStyle(fontSize: 14, color: c.textMuted))
          else ...[
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: formatHours(stat.medianHours!),
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
                  ),
                  TextSpan(
                    text: '  median',
                    style: TextStyle(fontSize: 12, color: c.textMuted),
                  ),
                ],
              ),
            ),
            Text(
              'average ${formatHours(stat.averageHours ?? stat.medianHours!)} · ${plural(stat.reports, 'report')}',
              style: TextStyle(fontSize: 12, color: c.textMuted),
            ),
          ],
        ],
      ),
    );
  }
}

class BarPart {
  const BarPart(this.value, this.color, [this.label]);
  final int value;
  final Color color;
  final String? label;
}

class BarRow {
  const BarRow(this.label, this.parts);
  final String label;
  final List<BarPart> parts;
  int get total => parts.fold(0, (s, p) => s + p.value);
}

/// Horizontal bars, one row per category (optionally stacked), with the count printed next to
/// each bar: readable on a phone and fully described for screen readers.
class SimpleBars extends StatelessWidget {
  const SimpleBars({super.key, required this.rows, this.legend});

  final List<BarRow> rows;
  final List<(String, Color)>? legend;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    final maxTotal = rows.fold<int>(0, (m, r) => r.total > m ? r.total : m);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final r in rows)
          Semantics(
            label: '${r.label}: ${r.parts.length == 1 ? r.total : r.parts.map((p) => '${p.label} ${p.value}').join(', ')}',
            excludeSemantics: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final labelWidth = (constraints.maxWidth * 0.36).clamp(90.0, 180.0);
                  final barSpace = constraints.maxWidth - labelWidth - 48;
                  return Row(
                    children: [
                      SizedBox(
                        width: labelWidth,
                        child: Text(
                          r.label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: c.textSecondary),
                        ),
                      ),
                      SizedBox(
                        width: barSpace,
                        child: Row(
                          children: [
                            for (final p in r.parts)
                              if (p.value > 0)
                                Tooltip(
                                  message: '${p.label ?? r.label}: ${p.value}',
                                  child: Container(width: maxTotal == 0 ? 0 : (barSpace * p.value / maxTotal).clamp(2.0, barSpace), height: 18, color: p.color),
                                ),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: 48,
                        child: Text(
                          '${r.total}',
                          textAlign: TextAlign.right,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        if (legend != null) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 16,
            runSpacing: 4,
            children: [
              for (final (label, color) in legend!)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(width: 10, height: 10, color: color),
                    const SizedBox(width: 6),
                    Text(label, style: TextStyle(fontSize: 12, color: c.textSecondary)),
                  ],
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Reports per period as columns (fl_chart).
class _OverTimeChart extends StatelessWidget {
  const _OverTimeChart({required this.points});

  final List<(String, int)> points;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    final maxY = points.fold<int>(0, (m, p) => p.$2 > m ? p.$2 : m);
    final step = (points.length / 8).ceil().clamp(1, 1 << 31);
    final axis = TextStyle(fontSize: 11, color: c.textMuted);
    return Semantics(
      label: 'Reports submitted over time. ${points.where((p) => p.$2 > 0).map((p) => '${p.$1}: ${p.$2}').join(', ')}',
      excludeSemantics: true,
      child: SizedBox(
        height: 260,
        child: BarChart(
          BarChartData(
            maxY: (maxY == 0 ? 1 : maxY * 1.15).toDouble(),
            alignment: BarChartAlignment.spaceAround,
            gridData: FlGridData(
              drawVerticalLine: false,
              horizontalInterval: maxY <= 5 ? 1 : null,
              getDrawingHorizontalLine: (_) => FlLine(color: c.border, strokeWidth: 1),
            ),
            borderData: FlBorderData(show: false),
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                getTooltipColor: (_) => Palette.ink900,
                getTooltipItem: (group, _, rod, _) => BarTooltipItem(
                  '${points[group.x].$1}\n${rod.toY.toInt()} report${rod.toY == 1 ? '' : 's'}',
                  const TextStyle(color: Palette.white, fontSize: 12),
                ),
              ),
            ),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(),
              rightTitles: const AxisTitles(),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 32,
                  interval: maxY <= 5 ? 1 : null,
                  getTitlesWidget: (value, meta) => value % 1 == 0
                      ? SideTitleWidget(
                          meta: meta,
                          child: Text(value.toInt().toString(), style: axis),
                        )
                      : const SizedBox.shrink(),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 28,
                  getTitlesWidget: (value, meta) {
                    final i = value.toInt();
                    if (i < 0 || i >= points.length || i % step != 0) return const SizedBox.shrink();
                    return SideTitleWidget(
                      meta: meta,
                      child: Text(points[i].$1, style: axis),
                    );
                  },
                ),
              ),
            ),
            barGroups: [
              for (var i = 0; i < points.length; i++)
                BarChartGroupData(
                  x: i,
                  barRods: [
                    BarChartRodData(
                      toY: points[i].$2.toDouble(),
                      color: _ChartColors.blue,
                      width: (600 / points.length).clamp(3.0, 28.0),
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
