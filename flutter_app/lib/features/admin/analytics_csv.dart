import '../../core/format/labels.dart';
import '../../data/models/analytics.dart';
import '../../data/models/report.dart';

const analyticsStatusOrder = [
  ReportStatus.SUBMITTED,
  ReportStatus.UNDER_REVIEW,
  ReportStatus.ACCEPTED,
  ReportStatus.DELAYED,
  ReportStatus.REJECTED,
  ReportStatus.COMPLETED,
];
const analyticsSeverityOrder = <SeverityLevel?>[SeverityLevel.HIGH, SeverityLevel.MEDIUM, SeverityLevel.LOW, null];

String severityName(SeverityLevel? s) => s == null ? 'Not estimated' : severityLabel(s);

/// Quotes a CSV cell when needed; cells that could be read as formulas are prefixed so
/// spreadsheets treat them as text (CSV injection).
String csvCell(Object? value) {
  final text = '${value ?? ''}';
  final safe = RegExp(r'^[=+\-@]').hasMatch(text) ? "'$text" : text;
  return RegExp(r'[",\n]').hasMatch(safe) ? '"${safe.replaceAll('"', '""')}"' : safe;
}

/// Exactly the numbers shown on the analytics page (same period, same counting rules), built on
/// the device from the analytics response: no extra request and no personal data. The BOM makes
/// Excel read the file as UTF-8. Rows match the React export.
String analyticsCsv(AdminAnalytics a) {
  final rows = <List<Object?>>[
    ['Section', 'Item', 'Value'],
    ['Range', 'From (UTC)', a.from ?? 'all time'],
    ['Range', 'To (UTC)', a.to ?? 'all time'],
    ['Range', 'Grouped by', a.granularity.name],
    ['Totals', 'Reports', a.total],
    for (final p in a.overTime) ['Reports submitted', p.period, p.count],
    for (final s in analyticsStatusOrder) ['By status', reportStatusLabel(s), a.byStatus[s]],
    for (final s in analyticsSeverityOrder) ['By severity', severityName(s), a.bySeverity[s]],
    for (final c in a.byClass) ['Damage types (reports with at least one)', damageClassLabel(c.className), c.reports],
    ['Damage types (reports with at least one)', 'No damage detected', a.noDetections],
    ['Damage types (reports with at least one)', 'Not analysed', a.aiFailed],
    ['Repair progress', 'Not assigned', a.repairProgress.unassigned],
    ['Repair progress', 'Pending', a.repairProgress.pending],
    ['Repair progress', 'Working', a.repairProgress.working],
    ['Repair progress', 'Awaiting confirmation', a.repairProgress.awaitingConfirmation],
    ['Repair progress', 'Completed', a.repairProgress.completed],
    for (final w in a.engineerWorkload) ...[
      ['Engineer workload: ${w.fullName}', 'Open', w.open],
      ['Engineer workload: ${w.fullName}', 'Awaiting confirmation', w.awaitingConfirmation],
      ['Engineer workload: ${w.fullName}', 'Completed', w.completed],
    ],
    for (final (label, stat) in [('To review started', a.toReview), ('To first decision', a.toDecision), ('To confirmed repair', a.toCompletion)]) ...[
      ['Turnaround: $label', 'Reports', stat.reports],
      ['Turnaround: $label', 'Median hours', stat.medianHours ?? ''],
      ['Turnaround: $label', 'Average hours', stat.averageHours ?? ''],
    ],
    for (final l in a.locationRows) ...[
      ['Location: ${locationStatusLabel(l.status)}', 'Reports', l.reports],
      ['Location: ${locationStatusLabel(l.status)}', 'Needs review', l.needsReview],
    ],
  ];
  return '﻿${rows.map((r) => r.map(csvCell).join(',')).join('\r\n')}';
}

String analyticsCsvFileName(AdminAnalytics a) => 'road-damage-analytics_${a.from ?? 'all'}_${a.to ?? 'time'}.csv';
