import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/format/labels.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../data/models/report.dart';
import 'protected_image.dart';
import 'ui.dart';

/// The AI's bounding boxes over a photo. Boxes are in pixels of the stored display image, so
/// they are scaled to fractions and stay aligned at any display size.
class DetectionBoxes extends StatelessWidget {
  const DetectionBoxes({super.key, required this.image, required this.detections});

  final ReportImage image;
  final List<Detection> detections;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final sx = constraints.maxWidth / image.width;
        final sy = constraints.maxHeight / image.height;
        return Stack(clipBehavior: Clip.none, children: [for (final d in detections) _box(d, sx, sy)]);
      },
    );
  }

  Widget _box(Detection d, double sx, double sy) {
    final color = detectionColor(d.className);
    // A label above a box at the very top of the photo would be cut off: put it inside instead.
    final labelInside = d.box.y1 / image.height < 0.08;
    final label = Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      color: color,
      child: Text(
        '${damageClassLabel(d.className)} ${formatConfidence(d.confidence)}',
        maxLines: 1,
        softWrap: false,
        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Palette.ink900, height: 1.2),
      ),
    );
    return Positioned(
      left: d.box.x1 * sx,
      top: d.box.y1 * sy,
      width: (d.box.x2 - d.box.x1) * sx,
      height: (d.box.y2 - d.box.y1) * sy,
      child: IgnorePointer(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(border: Border.all(color: color, width: 3)),
              ),
            ),
            if (labelInside) Positioned(left: 0, top: 0, child: label) else Positioned(left: 0, bottom: null, top: -20, child: label),
          ],
        ),
      ),
    );
  }
}

/// A report or repair photo loaded through the authorised API, with the AI's boxes on top.
/// With detections the viewer offers show/hide; every photo can be enlarged.
class ReportPhoto extends StatefulWidget {
  const ReportPhoto({super.key, required this.image, this.detections = const [], this.alt = 'Reported road damage'});

  final ReportImage image;
  final List<Detection> detections;
  final String alt;

  @override
  State<ReportPhoto> createState() => _ReportPhotoState();
}

class _ReportPhotoState extends State<ReportPhoto> {
  bool _showBoxes = true;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    final hasDetections = widget.detections.isNotEmpty;
    return ClipRRect(
      borderRadius: BorderRadius.circular(Radii.sm),
      child: ColoredBox(
        color: c.surfaceMuted,
        child: AspectRatio(
          aspectRatio: widget.image.width / widget.image.height,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ProtectedImage(
                url: widget.image.url,
                semanticLabel: widget.alt,
                loading: const Center(child: Spinner()),
                errorBuilder: (context, message) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(LucideIcons.imageOff, size: 24, color: c.textMuted),
                        const SizedBox(height: 8),
                        Text(message, textAlign: TextAlign.center, style: context.text.bodySmall),
                      ],
                    ),
                  ),
                ),
              ),
              if (_showBoxes && hasDetections) DetectionBoxes(image: widget.image, detections: widget.detections),
              Positioned(
                right: 8,
                bottom: 8,
                child: Row(
                  children: [
                    if (hasDetections)
                      _OverlayButton(
                        icon: _showBoxes ? LucideIcons.eyeOff : LucideIcons.eye,
                        label: _showBoxes ? 'Hide detections' : 'Show detections',
                        onTap: () => setState(() => _showBoxes = !_showBoxes),
                      ),
                    const SizedBox(width: 6),
                    _OverlayButton(icon: LucideIcons.maximize2, tooltip: 'Enlarge photo', onTap: () => _openLightbox(context)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openLightbox(BuildContext context) {
    Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder<void>(
        opaque: false,
        barrierDismissible: true,
        barrierColor: Palette.ink950.withValues(alpha: 0.92),
        barrierLabel: 'Close enlarged photo',
        pageBuilder: (context, _, _) => _Lightbox(image: widget.image, detections: _showBoxes ? widget.detections : const [], alt: widget.alt),
        transitionsBuilder: (context, animation, _, child) => FadeTransition(opacity: animation, child: child),
      ),
    );
  }
}

class _OverlayButton extends StatelessWidget {
  const _OverlayButton({required this.icon, required this.onTap, this.label, this.tooltip});

  final IconData icon;
  final VoidCallback onTap;
  final String? label;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final button = Material(
      color: Palette.ink900.withValues(alpha: 0.85),
      borderRadius: BorderRadius.circular(Radii.sm),
      child: InkWell(
        borderRadius: BorderRadius.circular(Radii.sm),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 36, minWidth: 36),
          padding: EdgeInsets.symmetric(horizontal: label == null ? 0 : 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: Palette.white),
              if (label != null) ...[
                const SizedBox(width: 6),
                Text(
                  label!,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Palette.white),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    return Semantics(
      button: true,
      label: label ?? tooltip,
      child: tooltip == null ? button : Tooltip(message: tooltip!, child: button),
    );
  }
}

/// Full-screen view of one photo with pinch/scroll zoom. Escape, the close button or the backdrop
/// close it.
class _Lightbox extends StatelessWidget {
  const _Lightbox({required this.image, required this.detections, required this.alt});

  final ReportImage image;
  final List<Detection> detections;
  final String alt;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      label: 'Enlarged photo',
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(onTap: () => Navigator.of(context).pop(), behavior: HitTestBehavior.opaque),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: InteractiveViewer(
                maxScale: 5,
                child: AspectRatio(
                  aspectRatio: image.width / image.height,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ProtectedImage(
                        url: image.url,
                        semanticLabel: alt,
                        loading: const Center(child: Spinner(color: Palette.white)),
                      ),
                      if (detections.isNotEmpty) DetectionBoxes(image: image, detections: detections),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: MediaQuery.paddingOf(context).top + 12,
            right: 12,
            child: Material(
              color: Palette.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(Radii.sm),
              child: IconButton(
                tooltip: 'Close enlarged photo',
                autofocus: true,
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(LucideIcons.x, color: Palette.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Small square preview for lists and cards (lists build lazily, so off-screen photos are not
/// downloaded).
class ReportThumb extends StatelessWidget {
  const ReportThumb({super.key, required this.image, this.size = 48});

  final ReportImage? image;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Radii.sm),
        child: Container(
          width: size,
          height: size,
          color: c.border,
          child: image == null
              ? Icon(LucideIcons.imageOff, size: 16, color: c.textMuted)
              : ProtectedImage(
                  url: image!.url,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _) => Icon(LucideIcons.imageOff, size: 16, color: c.textMuted),
                ),
        ),
      ),
    );
  }
}
