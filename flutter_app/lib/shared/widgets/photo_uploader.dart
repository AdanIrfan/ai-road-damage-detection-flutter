import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_error.dart';
import '../../core/theme/app_theme.dart';
import '../../data/api/photo_upload.dart';
import 'ui.dart';

/// Uploads photos one at a time (each its own request). Checks type and size first for quick
/// feedback; the server checks the real content and the per-attempt limit.
/// Phones can also take the repair photo with the camera.
class PhotoUploader extends StatefulWidget {
  const PhotoUploader({super.key, required this.label, required this.count, required this.max, required this.onUpload, this.picker});

  final String label;

  /// Photos already uploaded for the current attempt.
  final int count;
  final int max;
  final Future<void> Function(PhotoUpload photo) onUpload;
  final ImagePicker? picker;

  @override
  State<PhotoUploader> createState() => _PhotoUploaderState();
}

class _PhotoUploaderState extends State<PhotoUploader> {
  bool _busy = false;
  String? _error;

  int get _remaining => (widget.max - widget.count).clamp(0, widget.max);

  Future<void> _pick({required bool camera}) async {
    setState(() => _error = null);
    final picker = widget.picker ?? ImagePicker();
    List<XFile> files;
    try {
      if (camera) {
        final file = await picker.pickImage(source: ImageSource.camera);
        files = file == null ? const [] : [file];
      } else {
        files = await picker.pickMultiImage(limit: _remaining > 1 ? _remaining : null);
      }
    } catch (_) {
      setState(() => _error = camera ? 'The camera could not be opened.' : 'The photos could not be opened.');
      return;
    }
    files = files.take(_remaining).toList();
    if (files.isEmpty) return;

    final uploads = <PhotoUpload>[];
    for (final file in files) {
      if (await file.length() > maxPhotoBytes) {
        setState(() => _error = 'A photo is larger than 10 MB.');
        return;
      }
      final bytes = await file.readAsBytes();
      final mime = detectImageMime(bytes);
      if (mime == null) {
        setState(() => _error = 'Choose JPEG or PNG photos.');
        return;
      }
      uploads.add(PhotoUpload(bytes: bytes, mimeType: mime));
    }
    setState(() => _busy = true);
    try {
      for (final photo in uploads) {
        await widget.onUpload(photo);
      }
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    final full = _remaining == 0;
    final canUseCamera = !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);
    return Gap(
      gap: 8,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.label,
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: c.textSecondary),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (canUseCamera)
              AppButton(
                label: 'Take photo',
                icon: LucideIcons.camera,
                variant: ButtonVariant.secondary,
                onPressed: _busy || full ? null : () => _pick(camera: true),
              ),
            AppButton(
              label: 'Choose photos',
              icon: LucideIcons.images,
              variant: ButtonVariant.secondary,
              onPressed: _busy || full ? null : () => _pick(camera: false),
            ),
            if (_busy) const Spinner(size: 20),
          ],
        ),
        Text(
          '${widget.count} of ${widget.max} photos for this attempt · JPEG or PNG, up to 10 MB each${full ? ' · limit reached' : ''}',
          style: TextStyle(fontSize: 12, color: c.textMuted),
        ),
        if (_error != null) AppAlert(_error!),
      ],
    );
  }
}
