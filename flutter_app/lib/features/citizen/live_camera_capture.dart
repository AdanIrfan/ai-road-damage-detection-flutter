import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/platform/location_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../data/api/photo_upload.dart';
import '../../data/api/reports_api.dart';
import '../../data/models/report.dart';
import '../../shared/widgets/maps.dart';
import '../../shared/widgets/ui.dart';

/// A photo taken with the live camera together with the device location.
class LiveCapture {
  const LiveCapture({required this.photo, required this.location, required this.accuracyMeters});

  final PhotoUpload photo;
  final LatLngValue location;

  /// Accuracy reported by the device for exactly this reading, in metres.
  final double accuracyMeters;
}

/// Takes a photo with the device camera together with the device's location
/// (port of the React LiveCameraCapture).
///
/// Location: a fresh high-accuracy watch starts when this step opens (never a cached position).
/// Devices usually report a coarse fix first and improve over a few seconds, so the citizen sees
/// the live coordinates and accuracy, and the photo uses the most precise reading reported in the
/// last 30 seconds — always a real reading, unchanged. Poor accuracy is shown honestly; the report
/// is flagged for review by the backend, never rejected.
///
/// Browsers allow camera and location only on HTTPS or localhost, and only with permission. Phones
/// ask for the camera and location permissions the first time.
class LiveCameraCapture extends StatefulWidget {
  const LiveCameraCapture({super.key, required this.value, required this.onCapture, required this.onReset, this.location = const LocationService()});

  final LiveCapture? value;
  final ValueChanged<LiveCapture> onCapture;
  final VoidCallback onReset;
  final LocationService location;

  @override
  State<LiveCameraCapture> createState() => _LiveCameraCaptureState();
}

enum _CameraState { starting, ready, error }

class _LiveCameraCaptureState extends State<LiveCameraCapture> {
  CameraController? _camera;
  _CameraState _cameraState = _CameraState.starting;
  String? _cameraError;
  bool _capturing = false;
  String? _captureError;
  int _cameraAttempt = 0;

  final List<GpsReading> _readings = [];
  GpsReading? _best;
  String? _gpsError;
  bool _gpsWaiting = true;
  StreamSubscription<GpsReading>? _gpsSub;

  @override
  void initState() {
    super.initState();
    if (widget.value == null) _startAll();
  }

  @override
  void didUpdateWidget(covariant LiveCameraCapture oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != null && widget.value == null) _startAll();
  }

  @override
  void dispose() {
    _stopAll();
    super.dispose();
  }

  void _startAll() {
    _startCamera();
    _startGps();
  }

  void _stopAll() {
    _gpsSub?.cancel();
    _gpsSub = null;
    final camera = _camera;
    _camera = null;
    camera?.dispose();
  }

  Future<void> _startCamera() async {
    final attempt = ++_cameraAttempt;
    setState(() {
      _cameraState = _CameraState.starting;
      _cameraError = null;
    });
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw CameraException('NoCamera', 'No camera');
      final back = cameras.where((c) => c.lensDirection == CameraLensDirection.back).firstOrNull ?? cameras.first;
      final controller = CameraController(back, ResolutionPreset.veryHigh, enableAudio: false, imageFormatGroup: kIsWeb ? null : ImageFormatGroup.jpeg);
      await controller.initialize();
      // The step was left (or restarted) while the camera opened: close the late camera at once.
      if (!mounted || attempt != _cameraAttempt || widget.value != null) {
        await controller.dispose();
        return;
      }
      await _camera?.dispose();
      setState(() {
        _camera = controller;
        _cameraState = _CameraState.ready;
      });
    } on CameraException catch (e) {
      if (!mounted || attempt != _cameraAttempt) return;
      final denied = e.code.contains('Denied') || e.code.contains('denied') || e.code == 'NotAllowedError';
      setState(() {
        _cameraState = _CameraState.error;
        _cameraError = denied
            ? (kIsWeb
                  ? 'Camera permission was denied. Allow camera access in your browser settings, or use gallery upload.'
                  : 'Camera permission was denied. Allow camera access for this app in your device settings, or use gallery upload.')
            : kIsWeb && !Uri.base.isScheme('https') && Uri.base.host != 'localhost' && Uri.base.host != '127.0.0.1'
            ? 'The camera is only available on a secure (HTTPS) connection. Use gallery upload instead.'
            : 'No camera could be started on this device. Use gallery upload instead.';
      });
    } catch (_) {
      if (!mounted || attempt != _cameraAttempt) return;
      setState(() {
        _cameraState = _CameraState.error;
        _cameraError = 'No camera could be started on this device. Use gallery upload instead.';
      });
    }
  }

  Future<void> _startGps() async {
    await _gpsSub?.cancel();
    _readings.clear();
    setState(() {
      _best = null;
      _gpsError = null;
      _gpsWaiting = true;
    });
    final startedAt = DateTime.now();
    try {
      await widget.location.ensurePermission();
    } on LocationFailure catch (f) {
      if (mounted) {
        setState(() {
          _gpsError = f.message;
          _gpsWaiting = false;
        });
      }
      return;
    }
    _gpsSub = widget.location.watch().listen(
      (reading) {
        // Defensive: never use a position produced before this step started.
        if (reading.timestamp.isBefore(startedAt.subtract(const Duration(seconds: 1)))) return;
        _readings.add(reading);
        if (_readings.length > 20) _readings.removeAt(0);
        if (mounted) {
          setState(() {
            _best = bestRecentReading(_readings) ?? reading;
            _gpsWaiting = false;
            _gpsError = null;
          });
        }
      },
      onError: (Object error) {
        if (mounted) {
          setState(() {
            _gpsError = error is LocationFailure ? error.message : 'Your location could not be determined. Try again or use gallery upload.';
            _gpsWaiting = false;
          });
        }
      },
    );
  }

  Future<void> _capture() async {
    final camera = _camera;
    final reading = bestRecentReading(_readings);
    if (camera == null || !camera.value.isInitialized || reading == null) return;
    setState(() {
      _capturing = true;
      _captureError = null;
    });
    try {
      final file = await camera.takePicture();
      final Uint8List bytes = await file.readAsBytes();
      final mime = detectImageMime(bytes);
      if (mime == null) throw StateError('unsupported');
      _stopAll();
      widget.onCapture(
        LiveCapture(
          photo: PhotoUpload(bytes: bytes, mimeType: mime),
          location: LatLngValue(reading.latitude, reading.longitude),
          accuracyMeters: reading.accuracy,
        ),
      );
    } catch (_) {
      if (mounted) setState(() => _captureError = 'The photo could not be taken. Please try again.');
    } finally {
      if (mounted) setState(() => _capturing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    final value = widget.value;
    if (value != null) {
      return Gap(
        gap: 16,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(Radii.sm),
            child: Container(
              color: c.surfaceMuted,
              constraints: const BoxConstraints(maxHeight: 384),
              width: double.infinity,
              child: Image.memory(value.photo.bytes, fit: BoxFit.contain, semanticLabel: 'Captured road damage'),
            ),
          ),
          LocationMap(value: value.location, accuracyMeters: value.accuracyMeters, height: 224),
          LocationSummary(latitude: value.location.latitude, longitude: value.location.longitude, accuracy: value.accuracyMeters),
          AppButton(label: 'Retake photo', variant: ButtonVariant.secondary, onPressed: widget.onReset),
        ],
      );
    }

    final hasLocation = _best != null;
    final camera = _camera;
    return Gap(
      gap: 16,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_cameraError != null) AppAlert(_cameraError!),
        if (_captureError != null) AppAlert(_captureError!),
        ClipRRect(
          borderRadius: BorderRadius.circular(Radii.sm),
          child: Container(
            color: Palette.ink900,
            width: double.infinity,
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: camera != null && _cameraState == _CameraState.ready
                  ? Center(child: CameraPreview(camera))
                  : _cameraState == _CameraState.starting
                  ? Semantics(
                      label: 'Starting camera',
                      child: const Center(child: Spinner(color: Palette.white)),
                    )
                  : const Center(child: Icon(LucideIcons.cameraOff, color: Palette.inkOnDark, size: 32)),
            ),
          ),
        ),
        Semantics(
          liveRegion: true,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: c.surfaceMuted,
              border: Border.all(color: c.border),
              borderRadius: BorderRadius.circular(Radii.sm),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_gpsWaiting && _best == null && _gpsError == null)
                  Row(
                    children: [
                      const Spinner(size: 16),
                      const SizedBox(width: 8),
                      Text('Finding your location…', style: TextStyle(color: c.textSecondary)),
                    ],
                  ),
                if (_best != null) LocationSummary(latitude: _best!.latitude, longitude: _best!.longitude, accuracy: _best!.accuracy, live: true),
                if (_gpsError != null) ...[
                  if (_best != null) const SizedBox(height: 8),
                  Text(_gpsError!, style: TextStyle(color: c.danger)),
                  const SizedBox(height: 8),
                  AppButton(label: 'Try location again', variant: ButtonVariant.secondary, size: ButtonSize.sm, onPressed: _startGps),
                ],
              ],
            ),
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            AppButton(
              label: hasLocation ? 'Take photo' : 'Waiting for location…',
              icon: LucideIcons.camera,
              size: ButtonSize.lg,
              loading: _capturing,
              onPressed: _cameraState == _CameraState.ready && hasLocation ? _capture : null,
            ),
            if (_cameraState == _CameraState.error)
              AppButton(label: 'Try camera again', variant: ButtonVariant.secondary, size: ButtonSize.lg, onPressed: _startCamera),
          ],
        ),
        Text(
          kIsWeb
              ? 'Your browser will ask for permission to use the camera and your location. Accuracy depends on your device: phones with GPS '
                    'are usually most accurate outdoors; laptops often estimate the location from Wi-Fi.'
              : 'The app asks for permission to use the camera and your location. Accuracy is usually best outdoors with GPS turned on.',
          style: TextStyle(fontSize: 12, color: c.textMuted),
        ),
      ],
    );
  }
}

/// Shows the exact coordinates and the accuracy the device reported, with an honest warning.
class LocationSummary extends StatelessWidget {
  const LocationSummary({super.key, required this.latitude, required this.longitude, required this.accuracy, this.live = false});

  final double latitude;
  final double longitude;
  final double accuracy;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    final poor = accuracy > gpsAccuracyWarningMeters;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            text: '${live ? 'Current location' : 'Location recorded with the photo'}: ',
            children: [
              TextSpan(
                text: '${latitude.toStringAsFixed(6)}, ${longitude.toStringAsFixed(6)}',
                style: monoStyle(context, size: 13, color: c.textSecondary),
              ),
              TextSpan(
                text: ' (accuracy ±${accuracy.round()} m)',
                style: TextStyle(color: poor ? c.warning : c.textMuted, fontWeight: poor ? FontWeight.w500 : FontWeight.w400),
              ),
            ],
          ),
          style: TextStyle(fontSize: 14, color: c.textSecondary),
        ),
        if (poor) ...[
          const SizedBox(height: 4),
          Text(
            'Your device reports low location accuracy. ${live ? 'Wait a few seconds, turn on precise location/GPS, or move outdoors. ' : ''}'
            'You can still submit: an administrator will check the location.',
            style: TextStyle(fontSize: 14, color: c.warning),
          ),
        ],
      ],
    );
  }
}
