import 'package:material_ui/material_ui.dart';

import '../../core/format/labels.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../data/models/report.dart';

/// Three deliberately different looks, so a row never shows identical pills:
///   report status → neutral pill with a coloured dot
///   severity      → 1 to 3 bars plus a label (never colour alone)
///   repair status → outlined or solid ink pill

Color statusDotColor(ReportStatus status) => switch (status) {
  ReportStatus.SUBMITTED => Palette.cobalt600,
  ReportStatus.UNDER_REVIEW => Palette.statusViolet,
  ReportStatus.ACCEPTED => Palette.statusTeal,
  ReportStatus.DELAYED => Palette.ink400,
  ReportStatus.REJECTED => Palette.danger700,
  ReportStatus.COMPLETED => Palette.sevLow,
};

class StatusPill extends StatelessWidget {
  const StatusPill(this.status, {super.key});

  final ReportStatus status;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    return Semantics(
      label: 'Status: ${reportStatusLabel(status)}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: c.surface,
          border: Border.all(color: c.border),
          borderRadius: BorderRadius.circular(Radii.pill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: statusDotColor(status), shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(
              reportStatusLabel(status),
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: c.text),
            ),
          ],
        ),
      ),
    );
  }
}

Color severityColor(SeverityLevel level) => switch (level) {
  SeverityLevel.LOW => Palette.sevLow,
  SeverityLevel.MEDIUM => Palette.sevMedium,
  SeverityLevel.HIGH => Palette.sevHigh,
};

/// `estimated` marks a value from the automatic heuristic (not corrected by an admin).
/// `level == null` means no severity exists (no detections, or the analysis failed).
class SeverityIndicator extends StatelessWidget {
  const SeverityIndicator({super.key, required this.level, this.estimated = false, this.large = false});

  final SeverityLevel? level;
  final bool estimated;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    final filled = switch (level) {
      null => 0,
      SeverityLevel.LOW => 1,
      SeverityLevel.MEDIUM => 2,
      SeverityLevel.HIGH => 3,
    };
    final heights = large ? [8.0, 14.0, 18.0] : [6.0, 10.0, 14.0];
    final text = level == null
        ? 'Not estimated'
        : estimated
        ? 'Estimated ${severityLabel(level!).toLowerCase()}'
        : severityLabel(level!);
    return Semantics(
      label: 'Severity: $text',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < 3; i++) ...[
            if (i > 0) const SizedBox(width: 2),
            Container(
              width: large ? 5 : 4,
              height: heights[i],
              decoration: BoxDecoration(color: level != null && i < filled ? severityColor(level!) : c.border, borderRadius: BorderRadius.circular(1)),
            ),
          ],
          const SizedBox(width: 8),
          Text(
            text,
            style: TextStyle(fontSize: large ? 16 : 13, height: 1, fontWeight: FontWeight.w600, color: level == null ? c.textMuted : c.text),
          ),
        ],
      ),
    );
  }
}

class RepairPill extends StatelessWidget {
  const RepairPill({super.key, required this.status, this.attempt});

  final RepairStatus status;
  final int? attempt;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    final (bg, border, fg) = switch (status) {
      RepairStatus.WORKING => (c.inverse, c.inverse, c.onInverse),
      RepairStatus.COMPLETED => (Colors.transparent, c.success, c.success),
      RepairStatus.PENDING => (Colors.transparent, c.textMuted, c.text),
    };
    final label = '${repairStatusLabel(status)}${attempt != null && attempt! > 1 ? ' · attempt $attempt' : ''}';
    return Semantics(
      label: 'Repair: $label',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        decoration: BoxDecoration(
          color: bg,
          border: Border.all(color: border),
          borderRadius: BorderRadius.circular(Radii.pill),
        ),
        child: Text(
          label,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg, height: 1.5),
        ),
      ),
    );
  }
}

/// "RD-7F3A2C" in mono. Display only; never used as an identifier.
class ReportRefText extends StatelessWidget {
  const ReportRefText(this.id, {super.key, this.strong = false});

  final String id;
  final bool strong;

  @override
  Widget build(BuildContext context) => Text(reportRef(id), style: monoStyle(context, color: strong ? context.civic.text : context.civic.textMuted));
}

/// Severity legend for maps: marker size AND colour show severity.
class SeverityLegend extends StatelessWidget {
  const SeverityLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    Widget item(String label, double size, Color fill, {Color? border}) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: fill,
            shape: BoxShape.circle,
            border: border == null ? null : Border.all(color: border, width: 2),
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: TextStyle(fontSize: 12, color: c.textSecondary)),
      ],
    );
    return Wrap(
      spacing: 16,
      runSpacing: 4,
      children: [
        item('High', 14, Palette.sevHigh),
        item('Medium', 12, Palette.sevMedium),
        item('Low', 10, Palette.sevLow),
        item('Not estimated', 10, Palette.white, border: Palette.ink500),
      ],
    );
  }
}

/// Shown wherever an estimated severity appears (CLAUDE.md §6).
class SeverityNote extends StatelessWidget {
  const SeverityNote({super.key});

  @override
  Widget build(BuildContext context) => Text(
    'The severity is an automatic estimate based on the size, number and confidence of the detected damage. '
    'It is not an engineering assessment; an administrator reviews every report.',
    style: context.text.bodySmall?.copyWith(fontSize: 12),
  );
}

/// Small swatch in the detection's box colour, used in detection lists.
class DetectionSwatch extends StatelessWidget {
  const DetectionSwatch(this.className, {super.key});

  final String className;

  @override
  Widget build(BuildContext context) => Container(
    width: 12,
    height: 12,
    decoration: BoxDecoration(
      color: detectionColor(className),
      border: Border.all(color: Palette.ink900, width: 3),
    ),
  );
}

/// One row per detection: swatch, class name, optional confidence bar, confidence text.
class DetectionList extends StatelessWidget {
  const DetectionList({super.key, required this.detections, this.showBar = false});

  final List<Detection> detections;
  final bool showBar;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    return Column(
      children: [
        for (var i = 0; i < detections.length; i++)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              border: i == 0 ? null : Border(top: BorderSide(color: c.border)),
            ),
            child: Row(
              children: [
                DetectionSwatch(detections[i].className),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(damageClassLabel(detections[i].className), style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
                if (showBar) ...[
                  ExcludeSemantics(
                    child: Container(
                      width: 96,
                      height: 6,
                      decoration: BoxDecoration(color: c.border, borderRadius: BorderRadius.circular(Radii.pill)),
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: detections[i].confidence.clamp(0, 1),
                        child: Container(
                          decoration: BoxDecoration(color: c.inverse, borderRadius: BorderRadius.circular(Radii.pill)),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Text('${formatConfidence(detections[i].confidence)} confidence', style: monoStyle(context, size: 13, color: c.textSecondary)),
              ],
            ),
          ),
      ],
    );
  }
}
