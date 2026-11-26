import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/api_error.dart';
import '../../core/format/labels.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../data/api/photo_upload.dart';
import '../../data/models/engineer.dart';
import '../../data/models/report.dart';
import '../../shared/widgets/dialogs.dart';
import '../../shared/widgets/maps.dart';
import '../../shared/widgets/photo_uploader.dart';
import '../../shared/widgets/report_indicators.dart';
import '../../shared/widgets/report_photo.dart';
import '../../shared/widgets/report_sections.dart';
import '../../shared/widgets/ui.dart';
import '../notifications/notifications_controller.dart';
import 'engineer_job_list.dart' show jobTitle;

/// One job for its assigned engineer: the current attempt's steps (start, photos, complete,
/// reopen), progress notes, the reported damage and its location. Never shows the citizen's
/// identity or the photo's EXIF location (the backend does not send them).
class EngineerJobDetailScreen extends ConsumerStatefulWidget {
  const EngineerJobDetailScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<EngineerJobDetailScreen> createState() => _EngineerJobDetailScreenState();
}

class _EngineerJobDetailScreenState extends ConsumerState<EngineerJobDetailScreen> {
  EngineerJob? _job;
  String? _loadError;
  (AlertTone, String)? _notice;
  bool _conflict = false;
  bool _busy = false;
  final _note = TextEditingController();

  @override
  void initState() {
    super.initState();
    _note.addListener(() => setState(() {}));
    _load(reset: true);
  }

  @override
  void didUpdateWidget(covariant EngineerJobDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id) _load(reset: true);
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    setState(() {
      if (reset) _job = null;
      _conflict = false;
    });
    try {
      final job = await ref.read(engineerApiProvider).get(widget.id);
      if (mounted) {
        setState(() {
          _job = job;
          _loadError = null;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() => _loadError = error is ApiError && error.status == 404 ? 'This job is not (or no longer) assigned to you.' : errorMessage(error));
      }
    }
  }

  void _fail(Object error) {
    if (error is ApiError && error.status == 409 && error.code == 'REPORT_STATE_CONFLICT') {
      setState(() => _conflict = true);
    } else if (error is ApiError && error.status == 404) {
      _load();
    } else {
      setState(() => _notice = (AlertTone.error, errorMessage(error)));
    }
  }

  Future<void> _changeStatus(RepairStatus status, String message, [String? note]) async {
    final job = _job;
    final attempt = job?.repair.currentAttempt;
    if (job == null || attempt == null) return;
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      final updated = await ref.read(engineerApiProvider).setRepairStatus(job.id, status, attempt, note);
      if (!mounted) return;
      setState(() {
        _job = updated;
        _notice = (AlertTone.success, message);
      });
      ref.read(unreadNotificationsProvider.notifier).refresh();
    } catch (error) {
      if (mounted) _fail(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addNote() async {
    final job = _job;
    final attempt = job?.repair.currentAttempt;
    if (job == null || attempt == null || _note.text.trim().isEmpty) return;
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      final updated = await ref.read(engineerApiProvider).addNote(job.id, _note.text.trim(), attempt);
      if (!mounted) return;
      _note.clear();
      setState(() {
        _job = updated;
        _notice = (AlertTone.success, 'Note added.');
      });
    } catch (error) {
      if (mounted) _fail(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _uploadPhoto(PhotoUpload photo) async {
    final job = _job;
    final attempt = job?.repair.currentAttempt;
    if (job == null || attempt == null) return;
    try {
      await ref.read(engineerApiProvider).addPhoto(job.id, photo, attempt);
    } on ApiError catch (error) {
      if (error.code == 'REPORT_STATE_CONFLICT' || error.status == 404) {
        _fail(error);
        return;
      }
      rethrow;
    }
    final updated = await ref.read(engineerApiProvider).get(job.id);
    if (mounted) setState(() => _job = updated);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    final back = LinkText('My jobs', icon: LucideIcons.chevronLeft, onTap: () => context.go('/engineer'));
    if (_loadError != null) return Gap(gap: 16, crossAxisAlignment: CrossAxisAlignment.start, children: [back, AppAlert(_loadError!)]);
    final job = _job;
    if (job == null) {
      return Semantics(
        label: 'Loading job',
        child: const ContentWidth(
          maxWidth: 1024,
          child: Gap(
            children: [
              FractionallySizedBox(alignment: Alignment.centerLeft, widthFactor: 0.66, child: Skeleton(height: 40)),
              Skeleton(height: 192, radius: Radii.lg),
              Skeleton(height: 288, radius: Radii.lg),
            ],
          ),
        ),
      );
    }
    final r = job.repair;
    final attempt = r.currentAttempt;
    final open = job.status == ReportStatus.ACCEPTED;
    final canStart = r.allowedTransitions.contains(RepairStatus.WORKING) && r.status == RepairStatus.PENDING;
    final canComplete = r.allowedTransitions.contains(RepairStatus.COMPLETED);
    final canReopen = r.allowedTransitions.contains(RepairStatus.WORKING) && r.status == RepairStatus.COMPLETED;
    final hasPhoto = r.currentAttemptPhotoCount > 0;
    final mapsUrl = Uri.parse(
      'https://www.openstreetmap.org/?mlat=${job.location.latitude}&mlon=${job.location.longitude}#map=18/${job.location.latitude}/${job.location.longitude}',
    );
    // The three things to do on an attempt, in order.
    final steps = [
      ('Start work', r.status != RepairStatus.PENDING, r.status == RepairStatus.PENDING ? 'Tell the administrator you have begun.' : null),
      (
        'Add repair photos (${r.currentAttemptPhotoCount} of ${r.maxPhotosPerAttempt})',
        hasPhoto,
        hasPhoto ? null : 'At least one photo of this attempt is needed.',
      ),
      ('Mark completed', r.status == RepairStatus.COMPLETED, r.status == RepairStatus.COMPLETED ? 'An administrator checks the repair and confirms it.' : null),
    ];

    return ContentWidth(
      maxWidth: 1024,
      child: Gap(
        children: [
          Align(alignment: Alignment.centerLeft, child: back),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.start,
            spacing: 12,
            runSpacing: 12,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  ReportRefText(job.id),
                  Semantics(header: true, child: Text(jobTitle(distinctClasses(job.detections)), style: context.text.headlineSmall)),
                  const SizedBox(height: 4),
                  Text('Reported ${formatDate(job.createdAt)} · assigned ${formatDate(job.assignedAt)}', style: TextStyle(fontSize: 13, color: c.textMuted)),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SeverityIndicator(level: job.severity.effective, estimated: job.severity.admin == null),
                  if (r.status != null) RepairPill(status: r.status!, attempt: attempt),
                  if (job.status == ReportStatus.COMPLETED) const AppBadge('Confirmed by admin', tone: BadgeTone.green),
                ],
              ),
            ],
          ),
          if (_conflict)
            AppAlert('This job was changed in the meantime (for example by an administrator).', action: LinkText('Reload the latest version', onTap: _load)),
          if (_notice != null) AppAlert(_notice!.$2, tone: _notice!.$1),
          if (r.latestFeedback != null && r.status == RepairStatus.COMPLETED && open)
            AppCard(
              accentTop: true,
              title: 'An administrator asked for more work',
              child: Gap(
                gap: 8,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(color: c.surfaceMuted, borderRadius: BorderRadius.circular(Radii.sm)),
                    child: Text(r.latestFeedback!.note ?? '', style: TextStyle(fontSize: 14, color: c.textSecondary)),
                  ),
                  Text(
                    'Reopening starts attempt ${(attempt ?? 0) + 1}. You will need new photos for it; earlier photos stay as evidence.',
                    style: TextStyle(fontSize: 12, color: c.textMuted),
                  ),
                ],
              ),
            ),
          if (open)
            AppCard(
              title: 'Attempt ${attempt ?? '–'}',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < steps.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Semantics(
                        label: '${steps[i].$1}${steps[i].$2 ? ', done' : ''}',
                        excludeSemantics: true,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 20,
                              height: 20,
                              margin: const EdgeInsets.only(top: 1),
                              alignment: Alignment.center,
                              decoration: steps[i].$2
                                  ? BoxDecoration(color: c.inverse, shape: BoxShape.circle)
                                  : BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(color: c.borderStrong, width: 2),
                                    ),
                              child: steps[i].$2
                                  ? Icon(LucideIcons.check, size: 12, color: c.onInverse)
                                  : Text(
                                      '${i + 1}',
                                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c.textMuted),
                                    ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    steps[i].$1,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: steps[i].$2 ? FontWeight.w600 : FontWeight.w500,
                                      color: steps[i].$2 ? c.text : c.textSecondary,
                                    ),
                                  ),
                                  if (steps[i].$3 != null) Text(steps[i].$3!, style: TextStyle(fontSize: 12, color: c.textMuted)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  const Divider(),
                  const SizedBox(height: 16),
                  Gap(
                    gap: 16,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (r.status == RepairStatus.PENDING || r.status == RepairStatus.WORKING)
                        PhotoUploader(label: 'Repair photos', count: r.currentAttemptPhotoCount, max: r.maxPhotosPerAttempt, onUpload: _uploadPhoto),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (canStart)
                            AppButton(
                              label: 'Start work',
                              size: ButtonSize.lg,
                              loading: _busy,
                              onPressed: () => _changeStatus(RepairStatus.WORKING, 'Work started.'),
                            ),
                          if (canComplete)
                            AppButton(
                              label: 'Mark completed',
                              size: ButtonSize.lg,
                              loading: _busy,
                              onPressed: hasPhoto ? () => _changeStatus(RepairStatus.COMPLETED, 'Marked as completed. An administrator will check it.') : null,
                            ),
                          if (canReopen && attempt != null)
                            AppButton(
                              label: 'Reopen as attempt ${attempt + 1}',
                              size: ButtonSize.lg,
                              variant: r.latestFeedback != null ? ButtonVariant.primary : ButtonVariant.secondary,
                              loading: _busy,
                              onPressed: () => showReasonDialog(
                                context,
                                title: 'Reopen repair (start attempt ${attempt + 1})',
                                description:
                                    'The repair goes back to Working as a new attempt. Photos from earlier attempts stay as evidence; '
                                    'you need at least one new photo before completing again.',
                                label: 'Note',
                                required: false,
                                maxLength: 1000,
                                confirmLabel: 'Reopen',
                                // Errors are shown on the page (notice / conflict banner); the dialog closes when done.
                                onConfirm: (text) => _changeStatus(RepairStatus.WORKING, 'Attempt ${attempt + 1} started.', text),
                              ),
                            ),
                        ],
                      ),
                      if (canComplete && !hasPhoto)
                        Text('Upload at least one photo of this attempt before marking it completed.', style: TextStyle(fontSize: 13, color: c.warning)),
                      if (r.status == RepairStatus.COMPLETED && r.latestFeedback == null)
                        Text('Waiting for an administrator to confirm the repair.', style: TextStyle(fontSize: 13, color: c.textMuted)),
                      Gap(
                        gap: 8,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AppTextField(label: 'Progress note', optional: true, controller: _note, maxLength: 1000, maxLines: 2, minLines: 2),
                          AppButton(
                            label: 'Add note',
                            variant: ButtonVariant.secondary,
                            loading: _busy,
                            onPressed: _note.text.trim().isEmpty ? null : _addNote,
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          TwoColumns(
            left: [
              AppCard(
                title: 'Reported damage',
                child: Gap(
                  gap: 16,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (job.image == null)
                      Text('No photo.', style: TextStyle(color: c.textMuted))
                    else
                      ReportPhoto(image: job.image!, detections: job.detections),
                    if (job.detections.isNotEmpty) DetectionList(detections: job.detections),
                    if (job.description != null)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(color: c.surfaceMuted, borderRadius: BorderRadius.circular(Radii.sm)),
                        child: Text(job.description!, style: TextStyle(fontSize: 14, color: c.textSecondary)),
                      ),
                    const SeverityNote(),
                  ],
                ),
              ),
              AppCard(
                title: 'Repair work',
                description: 'All attempts on this job. Earlier attempts are kept as evidence.',
                child: RepairAttempts(attempts: job.attempts),
              ),
            ],
            right: [
              AppCard(
                title: 'Location',
                flush: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    LocationMap(value: job.location, height: 256, rounded: false),
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Gap(
                        gap: 12,
                        children: [
                          Text(
                            '${job.location.latitude.toStringAsFixed(5)}, ${job.location.longitude.toStringAsFixed(5)}',
                            style: monoStyle(context, size: 13, color: c.textSecondary),
                          ),
                          AppButton(
                            label: 'Open in OpenStreetMap',
                            icon: LucideIcons.mapPin,
                            variant: ButtonVariant.secondary,
                            size: ButtonSize.lg,
                            expand: true,
                            onPressed: () => launchUrl(mapsUrl, mode: LaunchMode.externalApplication),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
