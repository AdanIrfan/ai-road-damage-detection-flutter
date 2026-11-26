import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../data/api/photo_upload.dart';
import '../../data/models/report.dart';
import '../../shared/widgets/maps.dart';
import '../../shared/widgets/ui.dart';

/// Reads a picked image without resizing or re-encoding it, so its EXIF data (including any GPS
/// position, which the backend compares with the selected place) reaches the backend unchanged.
/// Returns the upload or a friendly error message.
Future<(PhotoUpload?, String?)> readPickedPhoto(XFile file) async {
  final length = await file.length();
  if (length > maxPhotoBytes) return (null, 'The photo is larger than 10 MB. Choose a smaller photo.');
  final bytes = await file.readAsBytes();
  // Quick feedback only; the server checks the real file content again.
  final mime = detectImageMime(bytes);
  if (mime == null) return (null, 'Choose a JPEG or PNG photo.');
  return (PhotoUpload(bytes: bytes, mimeType: mime), null);
}

/// Choose an existing photo and pick the damage location on the map.
class GalleryPicker extends StatefulWidget {
  const GalleryPicker({super.key, required this.photo, required this.location, required this.onPhotoChanged, required this.onLocationChanged, this.picker});

  final PhotoUpload? photo;
  final LatLngValue? location;
  final ValueChanged<PhotoUpload?> onPhotoChanged;
  final ValueChanged<LatLngValue> onLocationChanged;
  final ImagePicker? picker;

  @override
  State<GalleryPicker> createState() => _GalleryPickerState();
}

class _GalleryPickerState extends State<GalleryPicker> {
  String? _error;
  bool _picking = false;

  Future<void> _pick() async {
    setState(() {
      _error = null;
      _picking = true;
    });
    try {
      // No maxWidth/imageQuality: resizing would re-encode the image and drop its EXIF location.
      final file = await (widget.picker ?? ImagePicker()).pickImage(source: ImageSource.gallery, requestFullMetadata: true);
      if (file == null) return;
      final (photo, error) = await readPickedPhoto(file);
      if (!mounted) return;
      setState(() => _error = error);
      widget.onPhotoChanged(photo);
    } catch (_) {
      if (mounted) setState(() => _error = 'The photo could not be opened. Choose another JPEG or PNG photo.');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    return Gap(
      gap: 20,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Gap(
          gap: 8,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Photo of the damage',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: c.textSecondary),
            ),
            AppButton(
              label: widget.photo == null ? 'Choose photo' : 'Choose a different photo',
              icon: LucideIcons.images,
              variant: ButtonVariant.secondary,
              loading: _picking,
              onPressed: _pick,
            ),
            Text('JPEG or PNG, up to 10 MB.', style: TextStyle(fontSize: 12, color: c.textMuted)),
            if (_error != null) AppAlert(_error!),
            if (widget.photo != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(Radii.sm),
                child: Container(
                  color: c.surfaceMuted,
                  width: double.infinity,
                  constraints: const BoxConstraints(maxHeight: 320),
                  child: Image.memory(widget.photo!.bytes, fit: BoxFit.contain, semanticLabel: 'Selected road damage'),
                ),
              ),
          ],
        ),
        Gap(
          gap: 8,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Where is the damage?',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: c.textSecondary),
            ),
            LocationMap(value: widget.location, onChanged: widget.onLocationChanged),
            Text(
              'If your photo contains location data, we compare it with the place you select. Reports are never rejected because of this; '
              'differences are checked by an administrator.',
              style: TextStyle(fontSize: 12, color: c.textMuted),
            ),
          ],
        ),
      ],
    );
  }
}
