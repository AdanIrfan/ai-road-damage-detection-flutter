import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_error.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../data/api/photo_upload.dart';
import '../../data/api/reports_api.dart';
import '../../data/models/report.dart';
import '../../shared/widgets/maps.dart';
import '../../shared/widgets/ui.dart';
import 'gallery_picker.dart';
import 'live_camera_capture.dart';

const _stepLabels = ['Method', 'Photo and location', 'Review'];

/// Guided report submission in three steps (React NewReportPage):
///   1. choose live camera or gallery upload
///   2. take or choose the photo and fix the location (camera: device GPS; gallery: map)
///   3. review, add an optional description, submit
class NewReportScreen extends ConsumerStatefulWidget {
  const NewReportScreen({super.key});

  @override
  ConsumerState<NewReportScreen> createState() => _NewReportScreenState();
}

class _NewReportScreenState extends ConsumerState<NewReportScreen> {
  int _step = 1;
  CaptureMethod? _method;
  LiveCapture? _live;
  PhotoUpload? _galleryPhoto;
  LatLngValue? _galleryLocation;
  final _description = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _description.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  ReportDraft? get _draft {
    if (_method == CaptureMethod.LIVE_CAMERA && _live != null) {
      return ReportDraft(
        captureMethod: CaptureMethod.LIVE_CAMERA,
        photo: _live!.photo,
        location: _live!.location,
        gpsAccuracyMeters: _live!.accuracyMeters,
        description: _description.text,
      );
    }
    if (_method == CaptureMethod.GALLERY_UPLOAD && _galleryPhoto != null && _galleryLocation != null) {
      return ReportDraft(captureMethod: CaptureMethod.GALLERY_UPLOAD, photo: _galleryPhoto!, location: _galleryLocation!, description: _description.text);
    }
    return null;
  }

  void _chooseMethod(CaptureMethod method) => setState(() {
    _method = method;
    _live = null;
    _galleryPhoto = null;
    _galleryLocation = null;
    _error = null;
    _step = 2;
  });

  Future<void> _submit() async {
    final draft = _draft;
    if (draft == null) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final report = await ref.read(reportsApiProvider).submit(draft);
      if (mounted) context.go('/reports/${report.id}', extra: true);
    } catch (error) {
      if (!mounted) return;
      final fields = error is ApiError ? error.fieldErrors.values.expand((e) => e).where((e) => e.isNotEmpty).toList() : const <String>[];
      setState(() {
        _error = fields.isNotEmpty ? fields.join(' ') : errorMessage(error);
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    final draft = _draft;
    return PopScope(
      canPop: !_submitting,
      child: ContentWidth(
        maxWidth: 672,
        child: Gap(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: _step == 1 ? 'Back to your reports' : 'Previous step',
                      onPressed: _submitting ? null : () => _step == 1 ? context.go('/reports') : setState(() => _step -= 1),
                      icon: const Icon(LucideIcons.chevronLeft),
                    ),
                    Expanded(
                      child: Semantics(header: true, child: Text('Report road damage', style: context.text.titleLarge)),
                    ),
                    Text('Step $_step of 3', style: TextStyle(fontSize: 13, color: c.textMuted)),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    for (var i = 0; i < 3; i++) ...[
                      if (i > 0) const SizedBox(width: 6),
                      Expanded(
                        child: Semantics(
                          label:
                              '${_stepLabels[i]}${i + 1 == _step
                                  ? ', current step'
                                  : i + 1 < _step
                                  ? ', done'
                                  : ''}',
                          excludeSemantics: true,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                height: 4,
                                decoration: BoxDecoration(
                                  color: i + 1 < _step ? c.inverse : (i + 1 == _step ? c.accent : c.border),
                                  borderRadius: BorderRadius.circular(Radii.pill),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _stepLabels[i],
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: i + 1 == _step ? FontWeight.w700 : (i + 1 < _step ? FontWeight.w600 : FontWeight.w500),
                                  color: i + 1 == _step ? c.accentText : (i + 1 < _step ? c.text : c.textMuted),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
            if (_step == 1) ..._stepOne(context),
            if (_step == 2 && _method != null) ..._stepTwo(context, draft),
            if (_step == 3 && draft != null) ..._stepThree(context, draft),
          ],
        ),
      ),
    );
  }

  List<Widget> _stepOne(BuildContext context) {
    final c = context.civic;
    return [
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('How do you want to add the photo?', style: context.text.titleMedium?.copyWith(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('Either way, the photo is analysed automatically and reviewed by an administrator.', style: TextStyle(fontSize: 14, color: c.textMuted)),
        ],
      ),
      _MethodCard(
        icon: LucideIcons.camera,
        title: 'Take a photo now',
        badge: 'Recommended',
        primary: true,
        description: 'Uses your camera. Your device location is recorded with the photo, so you do not pick it on a map.',
        onTap: () => _chooseMethod(CaptureMethod.LIVE_CAMERA),
      ),
      _MethodCard(
        icon: LucideIcons.images,
        title: 'Upload from gallery',
        description: 'Choose an existing photo, then select the place on a map. If the photo stores a location, it is compared with your choice.',
        onTap: () => _chooseMethod(CaptureMethod.GALLERY_UPLOAD),
      ),
      AppCard(
        title: 'For a useful report',
        child: Text(
          '•  Stand safely off the road.\n•  Keep the whole damaged area in the frame, in daylight if you can.\n•  One JPEG or PNG photo, up to 10 MB.',
          style: TextStyle(fontSize: 13, height: 1.6, color: c.textSecondary),
        ),
      ),
      Text('Your camera and location are used only for this report, and only with your permission.', style: TextStyle(fontSize: 12, color: c.textMuted)),
    ];
  }

  List<Widget> _stepTwo(BuildContext context, ReportDraft? draft) {
    final c = context.civic;
    final live = _method == CaptureMethod.LIVE_CAMERA;
    return [
      AppCard(
        title: live ? 'Take the photo' : 'Choose the photo and the place',
        child: live
            ? LiveCameraCapture(value: _live, onCapture: (v) => setState(() => _live = v), onReset: () => setState(() => _live = null))
            : GalleryPicker(
                photo: _galleryPhoto,
                location: _galleryLocation,
                onPhotoChanged: (p) => setState(() => _galleryPhoto = p),
                onLocationChanged: (l) => setState(() => _galleryLocation = l),
              ),
      ),
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 12,
        children: [
          LinkText('Use ${live ? 'gallery upload' : 'the camera'} instead', onTap: () => setState(() => _step = 1)),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (draft == null)
                Text(live ? 'Take a photo to continue.' : 'Choose a photo and select the place.', style: TextStyle(fontSize: 13, color: c.textMuted)),
              AppButton(
                label: 'Continue',
                trailingIcon: LucideIcons.chevronRight,
                size: ButtonSize.lg,
                onPressed: draft == null ? null : () => setState(() => _step = 3),
              ),
            ],
          ),
        ],
      ),
    ];
  }

  List<Widget> _stepThree(BuildContext context, ReportDraft draft) {
    final c = context.civic;
    final poor = draft.gpsAccuracyMeters != null && draft.gpsAccuracyMeters! > gpsAccuracyWarningMeters;
    return [
      AppCard(
        flush: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              color: c.surfaceMuted,
              constraints: const BoxConstraints(maxHeight: 288),
              child: Image.memory(draft.photo.bytes, fit: BoxFit.contain, semanticLabel: 'Your photo of the damage'),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      draft.captureMethod == CaptureMethod.LIVE_CAMERA ? 'Taken with the live camera' : 'Uploaded from your gallery',
                      style: TextStyle(fontSize: 13, color: c.textMuted),
                    ),
                  ),
                  TextButton(onPressed: _submitting ? null : () => setState(() => _step = 2), child: const Text('Change')),
                ],
              ),
            ),
          ],
        ),
      ),
      AppCard(
        flush: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LocationMap(value: draft.location, accuracyMeters: draft.gpsAccuracyMeters, height: 176, rounded: false),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(LucideIcons.mapPin, size: 20, color: c.text),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          draft.captureMethod == CaptureMethod.LIVE_CAMERA ? 'Location from your device' : 'Location you selected',
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                        ),
                        Text(
                          '${draft.location.latitude.toStringAsFixed(5)}, ${draft.location.longitude.toStringAsFixed(5)}'
                          '${draft.gpsAccuracyMeters != null ? ' · about ${draft.gpsAccuracyMeters!.round()} m' : ''}',
                          style: monoStyle(context, color: c.textSecondary),
                        ),
                        if (poor)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              'Low location accuracy. You can still submit: an administrator will check the location.',
                              style: TextStyle(fontSize: 13, color: c.warning),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Semantics(
                    label: poor ? 'Low accuracy' : 'Location set',
                    child: Icon(poor ? LucideIcons.triangleAlert : LucideIcons.circleCheck, size: 20, color: poor ? c.warning : c.success),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      AppTextField(
        label: 'Description',
        optional: true,
        controller: _description,
        maxLines: 3,
        minLines: 3,
        maxLength: descriptionMaxLength,
        showCounter: true,
        placeholder: 'For example: large pothole in the left lane near the bus stop',
      ),
      AppCard(
        title: 'What happens next',
        child: Text(
          '1.  Your photo is analysed automatically for visible damage.\n2.  An administrator reviews every report.\n3.  You get updates here in the app and by SMS.',
          style: TextStyle(fontSize: 13, height: 1.6, color: c.textSecondary),
        ),
      ),
      if (_error != null) AppAlert(_error!),
      AppButton(
        label: _submitting ? 'Submitting and analysing…' : 'Submit report',
        size: ButtonSize.lg,
        expand: true,
        loading: _submitting,
        onPressed: _submit,
      ),
      if (_submitting)
        Semantics(
          liveRegion: true,
          child: Text(
            'This can take up to half a minute while the photo is analysed. Please keep this screen open.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: c.textMuted),
          ),
        ),
    ];
  }
}

class _MethodCard extends StatelessWidget {
  const _MethodCard({required this.icon, required this.title, required this.description, required this.onTap, this.badge, this.primary = false});

  final IconData icon;
  final String title;
  final String description;
  final VoidCallback onTap;
  final String? badge;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    return Semantics(
      button: true,
      label: '$title. $description',
      excludeSemantics: true,
      child: Material(
        color: c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.xl),
          side: BorderSide(color: primary ? c.accent : c.border, width: primary ? 2 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          hoverColor: c.accentSoft,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(color: primary ? c.inverse : c.surfaceMuted, borderRadius: BorderRadius.circular(Radii.lg)),
                  child: Icon(icon, size: 24, color: primary ? c.onInverse : c.text),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                          if (badge != null)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(color: c.roadSoft, borderRadius: BorderRadius.circular(4)),
                              child: Text(
                                badge!,
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c.roadText),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(description, style: TextStyle(fontSize: 13, color: c.textMuted)),
                    ],
                  ),
                ),
                Icon(LucideIcons.chevronRight, size: 20, color: c.textMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
