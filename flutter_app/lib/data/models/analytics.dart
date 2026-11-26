import 'admin.dart';
import 'json.dart';
import 'report.dart';
import 'user.dart';

/// Mirrors backend src/services/analytics.service.ts. Every number is computed by the backend.
enum AnalyticsGranularity { day, week, month }

class TurnaroundStat {
  const TurnaroundStat({required this.reports, required this.medianHours, required this.averageHours});

  final int reports;
  final double? medianHours;
  final double? averageHours;

  factory TurnaroundStat.fromJson(dynamic value) {
    final json = asJson(value);
    return TurnaroundStat(
      reports: reqInt(json, 'reports'),
      medianHours: optDouble(json, 'medianHours'),
      averageHours: optDouble(json, 'averageHours'),
    );
  }
}

class PeriodCount {
  const PeriodCount(this.period, this.count);

  /// YYYY-MM-DD (UTC) start of the period.
  final String period;
  final int count;
}

class ClassCount {
  const ClassCount(this.className, this.reports);

  final String className;
  final int reports;
}

class EngineerWorkloadRow {
  const EngineerWorkloadRow({
    required this.engineerId,
    required this.fullName,
    required this.status,
    required this.open,
    required this.awaitingConfirmation,
    required this.completed,
  });

  final String engineerId;
  final String fullName;
  final AccountStatus status;
  final int open;
  final int awaitingConfirmation;
  final int completed;
}

class LocationRow {
  const LocationRow({required this.status, required this.reports, required this.needsReview});

  final LocationVerificationStatus status;
  final int reports;
  final int needsReview;
}

class RepairProgressCounts {
  const RepairProgressCounts({
    required this.unassigned,
    required this.pending,
    required this.working,
    required this.awaitingConfirmation,
    required this.completed,
  });

  final int unassigned;
  final int pending;
  final int working;
  final int awaitingConfirmation;
  final int completed;

  int get total => unassigned + pending + working + awaitingConfirmation + completed;
}

class AdminAnalytics {
  const AdminAnalytics({
    required this.from,
    required this.to,
    required this.granularity,
    required this.total,
    required this.overTime,
    required this.byStatus,
    required this.bySeverity,
    required this.byClass,
    required this.noDetections,
    required this.aiFailed,
    required this.repairProgress,
    required this.engineerWorkload,
    required this.locationRows,
    required this.locationNeedsReview,
    required this.toReview,
    required this.toDecision,
    required this.toCompletion,
  });

  final String? from;
  final String? to;
  final AnalyticsGranularity granularity;
  final int total;
  final List<PeriodCount> overTime;
  final Map<ReportStatus, int> byStatus;
  final Map<SeverityLevel?, int> bySeverity;
  final List<ClassCount> byClass;
  final int noDetections;
  final int aiFailed;
  final RepairProgressCounts repairProgress;
  final List<EngineerWorkloadRow> engineerWorkload;
  final List<LocationRow> locationRows;
  final int locationNeedsReview;
  final TurnaroundStat toReview;
  final TurnaroundStat toDecision;
  final TurnaroundStat toCompletion;

  factory AdminAnalytics.fromJson(dynamic value) {
    final json = asJson(value);
    final range = reqObject(json, 'range');
    final classes = reqObject(json, 'damageClasses');
    final rp = reqObject(json, 'repairProgress');
    final location = reqObject(json, 'location');
    final turnaround = reqObject(json, 'turnaround');
    return AdminAnalytics(
      from: optString(range, 'from'),
      to: optString(range, 'to'),
      granularity: AnalyticsGranularity.values.byName(reqString(range, 'granularity')),
      total: reqInt(json, 'total'),
      overTime: reqList(json, 'overTime', (e) {
        final p = asJson(e);
        return PeriodCount(reqString(p, 'period'), reqInt(p, 'count'));
      }),
      byStatus: countMap(json, 'byStatus', ReportStatus.values, (s) => s.name),
      bySeverity: severityCounts(json, 'bySeverity'),
      byClass: reqList(classes, 'byClass', (e) {
        final c = asJson(e);
        return ClassCount(reqString(c, 'className'), reqInt(c, 'reports'));
      }),
      noDetections: reqInt(classes, 'noDetections'),
      aiFailed: reqInt(classes, 'aiFailed'),
      repairProgress: RepairProgressCounts(
        unassigned: reqInt(rp, 'unassigned'),
        pending: reqInt(rp, 'pending'),
        working: reqInt(rp, 'working'),
        awaitingConfirmation: reqInt(rp, 'awaitingConfirmation'),
        completed: reqInt(rp, 'completed'),
      ),
      engineerWorkload: reqList(json, 'engineerWorkload', (e) {
        final w = asJson(e);
        return EngineerWorkloadRow(
          engineerId: reqString(w, 'engineerId'),
          fullName: reqString(w, 'fullName'),
          status: AccountStatus.values.byName(reqString(w, 'status')),
          open: reqInt(w, 'open'),
          awaitingConfirmation: reqInt(w, 'awaitingConfirmation'),
          completed: reqInt(w, 'completed'),
        );
      }),
      locationRows: reqList(location, 'byStatus', (e) {
        final l = asJson(e);
        return LocationRow(
          status: LocationVerificationStatus.values.byName(reqString(l, 'status')),
          reports: reqInt(l, 'reports'),
          needsReview: reqInt(l, 'needsReview'),
        );
      }),
      locationNeedsReview: reqInt(location, 'needsReview'),
      toReview: TurnaroundStat.fromJson(turnaround['toReview']),
      toDecision: TurnaroundStat.fromJson(turnaround['toDecision']),
      toCompletion: TurnaroundStat.fromJson(turnaround['toCompletion']),
    );
  }
}
