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
import '../../shared/widgets/dialogs.dart';
import '../../shared/widgets/maps.dart';
import '../../shared/widgets/progress_stepper.dart';
import '../../shared/widgets/report_indicators.dart';
import '../../shared/widgets/report_photo.dart';
import '../../shared/widgets/report_sections.dart';
import '../../shared/widgets/toast.dart';
import '../../shared/widgets/ui.dart';
import '../notifications/notifications_controller.dart';
import 'assign_engineer_dialog.dart';

/// One report for administrators: evidence, detections, severity (with correction), location
/// check, citizen, assignment, repair attempts, status history, and every workflow action the
/// backend currently allows (`allowedActions`). Opening it never changes its status.
class AdminReportDetailScreen extends ConsumerStatefulWidget {
  const AdminReportDetailScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<AdminReportDetailScreen> createState() => _AdminReportDetailScreenState();
}

class _Notice {
  const _Notice(this.tone, this.text);
  final AlertTone tone;
  final String text;
}

class _AdminReportDetailScreenState extends ConsumerState<AdminReportDetailScreen> {
  AdminReport? _report;
  String? _loadError;
  _Notice? _notice;
  bool _conflict = false;
  bool _busy = false;
  bool _retrying = false;
  PossibleDuplicates? _duplicates;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
    _loadDuplicates();
  }

  @override
  void didUpdateWidget(covariant AdminReportDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id) {
      _load(reset: true);
      _loadDuplicates();
    }
  }

  Future<void> _load({bool reset = false}) async {
    setState(() {
      if (reset) _report = null;
      _loadError = null;
      _conflict = false;
    });
    try {
      final report = await ref.read(adminApiProvider).get(widget.id);
      if (mounted) setState(() => _report = report);
    } catch (error) {
      if (mounted) setState(() => _loadError = errorMessage(error));
    }
  }

  /// Possible duplicates are a hint only. If the lookup fails the page works without it.
  void _loadDuplicates() {
    setState(() => _duplicates = null);
    ref.read(adminApiProvider).possibleDuplicates(widget.id).then((d) {
      if (mounted) setState(() => _duplicates = d);
    }, onError: (Object _) {});
  }

  /// Applies an action result. A 409 means the report changed (another admin, the engineer…).
  void _apply(AdminActionResult result, String message) {
    setState(() {
      _report = result.report;
      _conflict = false;
    });
    // The action may have created or cleared notifications for this admin.
    ref.read(unreadNotificationsProvider.notifier).refresh();
    if (result.notification == 'failed') {
      setState(() => _notice = _Notice(AlertTone.error, '$message The SMS to the citizen could not be sent; the decision is saved.'));
    } else {
      setState(() => _notice = null);
      Toast.success(result.notification == 'sent' ? '$message The citizen has been notified by SMS.' : message);
    }
  }

  /// Runs an action: errors propagate so a dialog can show them; a 409 shows the "changed in the
  /// meantime" banner (and the reason dialog closes itself on a 409).
  Future<void> _run(Future<AdminActionResult> Function() action, String message) async {
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      _apply(await action(), message);
    } on ApiError catch (error) {
      if (error.status == 409) setState(() => _conflict = true);
      rethrow;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// For buttons without a dialog: show the error instead of rethrowing.
  void _runDirect(Future<AdminActionResult> Function() action, String message) {
    _run(action, message).catchError((Object error) {
      if (!(error is ApiError && error.status == 409) && mounted) setState(() => _notice = _Notice(AlertTone.error, errorMessage(error)));
    });
  }

  Future<void> _retryAnalysis() async {
    final report = _report;
    if (report == null) return;
    setState(() {
      _retrying = true;
      _notice = null;
    });
    try {
      final (updated, outcome) = await ref.read(adminApiProvider).retryAnalysis(report.id);
      if (!mounted) return;
      setState(() {
        _report = updated;
        _conflict = false;
      });
      if (outcome == 'completed') {
        final found = updated.analysis.detections.length;
        Toast.success(found == 0 ? 'Analysis completed. No damage was detected automatically.' : 'Analysis completed. ${plural(found, 'detection')} found.');
      } else {
        setState(
          () => _notice = const _Notice(
            AlertTone.error,
            'The automatic analysis failed again. The report is unchanged; you can try again later or review the photo manually.',
          ),
        );
      }
    } catch (error) {
      if (error is ApiError && error.code == 'ANALYSIS_NOT_RETRYABLE') {
        // Someone else already re-ran it: show the current state.
        unawaited(_load());
      } else if (mounted) {
        setState(() => _notice = _Notice(AlertTone.error, errorMessage(error)));
      }
    } finally {
      if (mounted) setState(() => _retrying = false);
    }
  }

  Future<void> _decide(AdminReport r, String kind) {
    final api = ref.read(adminApiProvider);
    final delayed = r.status == ReportStatus.DELAYED;
    return switch (kind) {
      'accept' => showReasonDialog(
        context,
        title: 'Accept report',
        label: 'Note',
        required: false,
        maxLength: 500,
        confirmLabel: 'Accept',
        onConfirm: (t) => _run(() => api.decide(r.id, 'ACCEPT', t), 'Report accepted.'),
      ),
      'reject' => showReasonDialog(
        context,
        title: 'Reject report',
        description: 'The citizen will see this reason and receive it by SMS.',
        label: 'Reason',
        required: true,
        maxLength: 500,
        danger: true,
        confirmLabel: 'Reject',
        onConfirm: (t) => _run(() => api.decide(r.id, 'REJECT', t), 'Report rejected.'),
      ),
      _ => showReasonDialog(
        context,
        title: delayed ? 'Keep delayed' : 'Delay report',
        description: delayed
            ? 'Record a new reason. The citizen sees it in the app; no SMS is sent because the status does not change.'
            : 'The citizen will see this reason and receive it by SMS.',
        label: 'Reason',
        required: true,
        maxLength: 500,
        confirmLabel: delayed ? 'Keep delayed' : 'Delay',
        onConfirm: (t) => _run(() => api.decide(r.id, 'DELAY', t), delayed ? 'New delay reason recorded.' : 'Report delayed.'),
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    if (_loadError != null) {
      return Gap(
        gap: 16,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LinkText('Back to reports', onTap: () => context.go('/admin/reports')),
          AppAlert(_loadError!, action: LinkText('Try again', onTap: () => _load(reset: true))),
        ],
      );
    }
    final r = _report;
    if (r == null) {
      return Semantics(
        label: 'Loading report',
        child: const Gap(
          children: [
            Skeleton(height: 80, radius: Radii.lg),
            Skeleton(height: 64, radius: Radii.lg),
            Skeleton(height: 384, radius: Radii.lg),
          ],
        ),
      );
    }
    final actions = r.allowedActions;
    final attempt = r.assignment.currentAttempt;
    final engineer = r.assignment.engineer;
    final title = reportTitle(distinctClasses(r.analysis.detections), r.analysis.status);
    final noActions = !actions.review && !actions.decide && !actions.assign && !actions.confirmCompletion && !actions.feedback;
    final api = ref.read(adminApiProvider);

    final actionButtons = <Widget>[
      if (actions.review)
        AppButton(
          label: 'Start review',
          size: ButtonSize.lg,
          loading: _busy,
          onPressed: () => _runDirect(() => api.review(r.id), 'The report is now under review.'),
        ),
      if (actions.decide) ...[
        AppButton(label: 'Reject', size: ButtonSize.lg, variant: ButtonVariant.secondary, danger: true, onPressed: () => _decide(r, 'reject')),
        AppButton(
          label: r.status == ReportStatus.DELAYED ? 'Keep delayed' : 'Delay',
          size: ButtonSize.lg,
          variant: ButtonVariant.secondary,
          onPressed: () => _decide(r, 'delay'),
        ),
        AppButton(label: 'Accept report', size: ButtonSize.lg, onPressed: () => _decide(r, 'accept')),
      ],
      if (actions.feedback && attempt != null)
        AppButton(
          label: 'Needs more work',
          size: ButtonSize.lg,
          variant: ButtonVariant.secondary,
          onPressed: () => showReasonDialog(
            context,
            title: 'Ask for more work',
            description: 'The engineer will see this note on attempt $attempt and can reopen the repair. A new attempt then needs new photos.',
            label: 'What needs to be done',
            required: true,
            maxLength: 1000,
            confirmLabel: 'Send feedback',
            onConfirm: (t) => _run(() => api.feedback(r.id, t, attempt), 'Feedback sent to the engineer.'),
          ),
        ),
      if (actions.assign)
        AppButton(
          label: engineer == null ? 'Assign engineer' : 'Reassign',
          size: ButtonSize.lg,
          variant: engineer == null ? ButtonVariant.primary : ButtonVariant.secondary,
          onPressed: () async {
            final result = await showAssignEngineerDialog(context, reportId: r.id, isReassignment: engineer != null);
            if (result != null && mounted) _apply(result, engineer == null ? 'Engineer assigned.' : 'Report reassigned.');
          },
        ),
      if (actions.confirmCompletion && attempt != null)
        AppButton(
          label: 'Confirm repair completed',
          size: ButtonSize.lg,
          onPressed: () => showReasonDialog(
            context,
            title: 'Confirm repair completed',
            description: 'This marks the report as Completed (final) based on attempt $attempt, and notifies the citizen by SMS.',
            label: 'Note',
            required: false,
            maxLength: 500,
            confirmLabel: 'Confirm completion',
            onConfirm: (t) => _run(() => api.confirmCompletion(r.id, attempt, t), 'Repair confirmed. The report is completed.'),
          ),
        ),
      if (noActions)
        Text(
          r.status == ReportStatus.COMPLETED
              ? 'This report is completed.'
              : r.status == ReportStatus.REJECTED
              ? 'This report was rejected.'
              : 'No actions are available right now.',
          style: TextStyle(fontSize: 13, color: c.textMuted),
        ),
    ];

    final header = Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(Radii.lg),
        boxShadow: const [BoxShadow(color: Color(0x0F0E1A2B), blurRadius: 8, offset: Offset(0, 2))],
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 24,
        runSpacing: 12,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  LinkText('Reports', icon: LucideIcons.chevronLeft, size: 13, onTap: () => context.go('/admin/reports')),
                  Text('  /  ', style: TextStyle(fontSize: 13, color: c.textMuted)),
                  ReportRefText(r.id, strong: true),
                ],
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 10,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Semantics(header: true, child: Text(title, style: context.text.titleLarge)),
                  StatusPill(r.status),
                  if (r.assignment.repairStatus != null) RepairPill(status: r.assignment.repairStatus!, attempt: attempt),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                '${captureMethodLabel(r.captureMethod)} · submitted ${formatDate(r.createdAt)}'
                '${r.status != ReportStatus.COMPLETED && r.status != ReportStatus.REJECTED ? ' · open for ${formatAge(r.createdAt)}' : ''}',
                style: TextStyle(fontSize: 13, color: c.textMuted),
              ),
            ],
          ),
          Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: actionButtons),
        ],
      ),
    );

    final duplicates = _duplicates;
    return Gap(
      children: [
        header,
        if (_conflict)
          AppAlert('This report was changed in the meantime (by another admin or the engineer).', action: LinkText('Reload the latest version', onTap: _load)),
        if (_notice != null) AppAlert(_notice!.text, tone: _notice!.tone),
        if (actions.confirmCompletion)
          AppAlert(
            'The engineer marked attempt $attempt as completed. Check its photos under Repair work, then confirm, or ask for more work.',
            tone: AlertTone.info,
          ),
        if (engineer?.status == 'DEACTIVATED') const AppAlert("The assigned engineer's account is deactivated. Reassign this report."),
        if (duplicates != null && duplicates.matches.isNotEmpty)
          AppCard(
            accentTop: true,
            title:
                'Possible duplicate${duplicates.matches.length == 1 ? '' : 's'}: ${duplicates.matches.length} other report${duplicates.matches.length == 1 ? '' : 's'} nearby',
            description:
                'Within ${duplicates.radiusMeters} m of this location and submitted within ${duplicates.windowDays} days of it. This is a hint '
                'for your decision only: nothing is merged or rejected automatically.',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < duplicates.matches.length; i++)
                  InkWell(
                    onTap: () => context.go('/admin/reports/${duplicates.matches[i].id}'),
                    child: Container(
                      decoration: BoxDecoration(
                        border: i == 0 ? null : Border(top: BorderSide(color: c.border)),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Wrap(
                        spacing: 16,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ReportRefText(duplicates.matches[i].id, strong: true),
                          Text(
                            reportTitle(duplicates.matches[i].damageClasses, duplicates.matches[i].analysisStatus),
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                          StatusPill(duplicates.matches[i].status),
                          if (duplicates.matches[i].distanceMeters != null)
                            Text('${formatDistance(duplicates.matches[i].distanceMeters!)} away', style: monoStyle(context, size: 13, color: c.textSecondary)),
                          Text(formatDate(duplicates.matches[i].createdAt), style: TextStyle(fontSize: 13, color: c.textMuted)),
                          Text(
                            'Open',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.accentText),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        AppCard(
          child: ProgressStepper(
            status: r.status,
            repairActive: engineer != null,
            notes: {
              0: formatDate(r.createdAt),
              3: engineer == null ? 'Assign an engineer' : '${engineer.fullName}${attempt != null ? ' · attempt $attempt' : ''}',
              4: 'After you confirm the repair',
            },
          ),
        ),
        TwoColumns(
          left: [
            AppCard(
              title: 'Evidence and detections',
              child: Gap(
                gap: 16,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (r.image == null)
                    Text('No photo.', style: TextStyle(color: c.textMuted))
                  else
                    ReportPhoto(image: r.image!, detections: r.analysis.detections),
                  if (r.analysis.status == AiAnalysisStatus.FAILED)
                    Gap(
                      gap: 12,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppAlert(
                          'The automatic analysis failed (${r.analysis.errorCode ?? 'unknown reason'}). Review the photo manually, or run the analysis again.',
                          tone: AlertTone.info,
                        ),
                        if (actions.retryAnalysis)
                          Wrap(
                            spacing: 12,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              AppButton(
                                label: _retrying ? 'Analysing the photo…' : 'Retry analysis',
                                icon: LucideIcons.refreshCw,
                                variant: ButtonVariant.secondary,
                                loading: _retrying,
                                onPressed: _retryAnalysis,
                              ),
                              Text(
                                'Only the automatic results are updated. The status and your severity correction are not changed.',
                                style: TextStyle(fontSize: 12, color: c.textMuted),
                              ),
                            ],
                          ),
                      ],
                    )
                  else if (r.analysis.detections.isEmpty)
                    Text('No damage was detected automatically.', style: TextStyle(fontSize: 14, color: c.textSecondary))
                  else
                    DetectionList(detections: r.analysis.detections, showBar: true),
                  if (r.description != null)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(color: c.surfaceMuted, borderRadius: BorderRadius.circular(Radii.sm)),
                      child: Text.rich(
                        TextSpan(
                          children: [
                            const TextSpan(
                              text: "Citizen's description: ",
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            TextSpan(
                              text: r.description,
                              style: TextStyle(color: c.textSecondary),
                            ),
                          ],
                        ),
                        style: const TextStyle(fontSize: 14),
                      ),
                    ),
                ],
              ),
            ),
            AppCard(
              title: 'Repair work',
              description: 'Grouped by attempt. Earlier attempts are kept as evidence.',
              child: RepairAttempts(attempts: r.repairAttempts),
            ),
            AppCard(
              title: 'Status history',
              child: StatusTimeline(entries: r.statusHistory),
            ),
          ],
          right: [
            _SeverityCard(report: r, onSave: (level) => _run(() => api.setSeverity(r.id, level), 'Severity updated.')),
            AppCard(
              title: 'Location',
              flush: true,
              actions: AppBadge(locationStatusLabel(r.location.verificationStatus), tone: r.location.needsReview ? BadgeTone.amber : BadgeTone.green),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LocationMap(
                    value: r.location.point,
                    accuracyMeters: r.location.gpsAccuracyMeters,
                    comparison: r.location.exif == null
                        ? null
                        : ComparisonPoint(LatLngValue(r.location.exif!.latitude, r.location.exif!.longitude), 'Location stored in the photo (EXIF)'),
                    height: 256,
                    rounded: false,
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                    child: Gap(
                      gap: 8,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _LegendRow(
                          swatch: Container(
                            width: 12,
                            height: 12,
                            decoration: const BoxDecoration(color: Palette.cobalt600, shape: BoxShape.circle),
                          ),
                          label: r.captureMethod == CaptureMethod.LIVE_CAMERA ? 'Device GPS (marker)' : 'Selected by the citizen (marker)',
                          value: '${r.location.latitude.toStringAsFixed(5)}, ${r.location.longitude.toStringAsFixed(5)}',
                        ),
                        if (r.location.exif != null)
                          _LegendRow(
                            swatch: Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: Palette.danger200,
                                shape: BoxShape.circle,
                                border: Border.all(color: Palette.danger700, width: 2),
                              ),
                            ),
                            label:
                                'Stored in the photo (EXIF)${r.location.exif!.distanceMeters != null ? ' · ${formatDistance(r.location.exif!.distanceMeters!)} away' : ''}',
                            value: '${r.location.exif!.latitude.toStringAsFixed(5)}, ${r.location.exif!.longitude.toStringAsFixed(5)}',
                          ),
                        if (r.location.gpsAccuracyMeters != null)
                          Text('GPS accuracy: about ${r.location.gpsAccuracyMeters!.round()} m', style: TextStyle(fontSize: 13, color: c.textMuted)),
                        Text(locationStatusHelp(r.location.verificationStatus), style: TextStyle(fontSize: 13, color: c.textMuted)),
                        Text(
                          'Location findings only flag a report for your check; nothing is rejected automatically.',
                          style: TextStyle(fontSize: 12, color: c.textMuted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            AppCard(
              child: Gap(
                gap: 16,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Avatar(name: r.citizen.fullName),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Citizen', style: TextStyle(fontSize: 12, color: c.textMuted)),
                            Text(r.citizen.fullName, style: const TextStyle(fontWeight: FontWeight.w600)),
                            Text(r.citizen.mobileNumber, style: monoStyle(context, color: c.textSecondary)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Divider(),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Assignment', style: TextStyle(fontSize: 12, color: c.textMuted)),
                      if (engineer == null) ...[
                        const Text('Not assigned', style: TextStyle(fontWeight: FontWeight.w600)),
                        if (!actions.assign && r.status != ReportStatus.COMPLETED && r.status != ReportStatus.REJECTED)
                          Text('You can assign an engineer once the report is accepted.', style: TextStyle(fontSize: 13, color: c.textMuted)),
                      ] else ...[
                        LinkText(engineer.fullName, onTap: () => context.go('/admin/engineers/${engineer.id}')),
                        Text('Assigned ${formatDate(r.assignment.assignedAt)} · attempt $attempt', style: TextStyle(fontSize: 13, color: c.textMuted)),
                        LinkText('Message engineer', size: 13, onTap: () => context.go('/chat?with=${engineer.id}')),
                      ],
                      if (r.assignmentHistory.length > 1) ...[
                        const SizedBox(height: 8),
                        const Divider(),
                        const SizedBox(height: 8),
                        for (final a in r.assignmentHistory)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              'Attempt ${a.attempt}: ${a.engineer.fullName} by ${a.assignedBy.fullName}, ${formatDate(a.createdAt)}${a.reason != null ? ' — ${a.reason}' : ''}',
                              style: TextStyle(fontSize: 12, color: c.textMuted),
                            ),
                          ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _LegendRow extends StatelessWidget {
  const _LegendRow({required this.swatch, required this.label, required this.value});

  final Widget swatch;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    return Wrap(
      spacing: 8,
      runSpacing: 2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        swatch,
        Text(label, style: TextStyle(fontSize: 13, color: c.textSecondary)),
        Text(value, style: monoStyle(context, size: 13, color: c.textSecondary)),
      ],
    );
  }
}

class _SeverityCard extends StatefulWidget {
  const _SeverityCard({required this.report, required this.onSave});

  final AdminReport report;
  final Future<void> Function(SeverityLevel level) onSave;

  @override
  State<_SeverityCard> createState() => _SeverityCardState();
}

class _SeverityCardState extends State<_SeverityCard> {
  SeverityLevel? _saving;
  String? _error;

  Future<void> _save(SeverityLevel level) async {
    if (level == widget.report.severity.info.admin) return;
    setState(() {
      _saving = level;
      _error = null;
    });
    try {
      await widget.onSave(level);
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _saving = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    final r = widget.report;
    final admin = r.severity.info.admin;
    return AppCard(
      title: 'Estimated severity',
      actions: SeverityIndicator(level: r.severity.info.ai, estimated: true, large: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SeverityExplanation(status: r.analysis.status, level: r.severity.info.ai, score: r.analysis.severityScore, detections: r.analysis.detections),
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 16),
          Text.rich(
            TextSpan(
              text: 'Admin severity ',
              children: [
                TextSpan(
                  text:
                      '· ${admin == null ? 'not set' : '${severityLabel(admin)}${r.severity.adminSetBy != null ? ', set by ${r.severity.adminSetBy!.fullName}' : ''}'}',
                  style: TextStyle(fontWeight: FontWeight.w400, color: c.textMuted),
                ),
              ],
            ),
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Semantics(
            label: 'Set admin severity',
            child: Row(
              children: [
                for (final level in SeverityLevel.values) ...[
                  if (level != SeverityLevel.LOW) const SizedBox(width: 8),
                  Expanded(
                    child: Semantics(
                      selected: admin == level,
                      button: true,
                      child: Material(
                        color: admin == level ? c.inverse : c.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(Radii.sm),
                          side: BorderSide(color: admin == level ? c.inverse : c.borderStrong),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(Radii.sm),
                          onTap: _saving != null ? null : () => _save(level),
                          child: SizedBox(
                            height: 40,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (_saving == level) ...[Spinner(size: 14, color: admin == level ? c.onInverse : c.accent), const SizedBox(width: 6)],
                                Text(
                                  severityLabel(level),
                                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: admin == level ? c.onInverse : c.text),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text('Your correction is used everywhere; the automatic estimate is kept alongside it.', style: TextStyle(fontSize: 12, color: c.textMuted)),
          if (_error != null) ...[const SizedBox(height: 8), AppAlert(_error!)],
        ],
      ),
    );
  }
}
