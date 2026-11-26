import '../../data/models/report.dart';

/// Mirror of the backend's SEVERITY_CONFIG (backend/api/src/config/reports.ts), used ONLY to
/// explain a stored score. The backend computes and stores the score; the app never does.
/// [explainSeverity] re-adds the parts and reports them as inconsistent when they do not match the
/// stored score, so a backend change can never make the app show invented numbers.
abstract final class SeverityExplainer {
  static const classWeights = {
    'pothole': 1.0,
    'alligator_crack': 0.8,
    'longitudinal_crack': 0.5,
    'transverse_crack': 0.5,
  };
  static const unknownClassWeight = 1.0;
  static const mediumThreshold = 0.05;
  static const highThreshold = 0.15;

  /// The scale is drawn up to this score so both thresholds are visible.
  static const scaleMax = 0.2;

  /// Largest difference between the stored score and the re-added parts that is only rounding.
  static const tolerance = 0.0015;

  static double classWeight(String className) => classWeights[className] ?? unknownClassWeight;
}

class SeverityPart {
  const SeverityPart(this.detection, this.weight, this.part);

  final Detection detection;
  final double weight;
  final double part;
}

class SeverityBreakdown {
  const SeverityBreakdown(this.parts, this.total, this.consistent);

  final List<SeverityPart> parts;
  final double total;

  /// False when the stored score cannot be explained by the current weights.
  final bool consistent;
}

SeverityBreakdown explainSeverity(List<Detection> detections, double score) {
  final parts = [
    for (final d in detections)
      SeverityPart(d, SeverityExplainer.classWeight(d.className), d.areaFraction * d.confidence * SeverityExplainer.classWeight(d.className)),
  ];
  final total = parts.fold<double>(0, (sum, p) => sum + p.part);
  return SeverityBreakdown(parts, total, (total - score).abs() <= SeverityExplainer.tolerance);
}
