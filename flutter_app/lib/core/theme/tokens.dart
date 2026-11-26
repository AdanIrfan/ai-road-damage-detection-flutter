import 'package:flutter/painting.dart';

/// Civic Ink palette: the same values as the React app's `styles/index.css` `@theme` tokens.
/// Widgets never use raw hex values; they read semantic colours from [CivicColors]
/// (see app_theme.dart), which map these tokens for light and dark mode.
abstract final class Palette {
  static const ink950 = Color(0xFF0A1320);
  static const ink900 = Color(0xFF0E1A2B);
  static const ink800 = Color(0xFF16263D);
  static const ink700 = Color(0xFF22344F);
  static const ink600 = Color(0xFF334155);
  static const ink500 = Color(0xFF5B6675);
  static const ink400 = Color(0xFF8C96A3);
  static const ink300 = Color(0xFFC3CBD6);
  static const ink200 = Color(0xFFD5DBE4);
  static const ink150 = Color(0xFFE3E7ED);
  static const ink100 = Color(0xFFEEF1F5);
  static const inkOnDark = Color(0xFFC9D3E2);
  static const canvas = Color(0xFFF6F7F9);
  static const white = Color(0xFFFFFFFF);

  /// Brand: cobalt for actions and focus; road-marking yellow as a small accent only.
  static const cobalt50 = Color(0xFFF3F6FE);
  static const cobalt100 = Color(0xFFDFE7FD);
  static const cobalt500 = Color(0xFF4A72F0);
  static const cobalt600 = Color(0xFF2F5BEA);
  static const cobalt700 = Color(0xFF1E3FB8);
  static const road100 = Color(0xFFFFF6CC);
  static const road400 = Color(0xFFF5C518);
  static const road900 = Color(0xFF5C4A00);

  /// Meaning. Severity never relies on colour alone (see SeverityIndicator).
  static const sevHigh = Color(0xFFB42318);
  static const sevMedium = Color(0xFFE8A317);
  static const sevLow = Color(0xFF0F766E);
  static const danger50 = Color(0xFFFDF1EF);
  static const danger200 = Color(0xFFE4B4AE);
  static const danger700 = Color(0xFFB42318);
  static const success50 = Color(0xFFEEF8F6);
  static const success200 = Color(0xFFB7DDD8);
  static const success800 = Color(0xFF0B5F58);
  static const warning800 = Color(0xFF8A4B08);

  /// Report status dots (React indicators.tsx).
  static const statusViolet = Color(0xFF6D4AD6);
  static const statusTeal = Color(0xFF0E7490);

  /// Detection box colours per damage class (React ReportPhoto.tsx). Visible on road photos and
  /// different in lightness as well as hue. Unknown classes get white, never hidden.
  static const classPothole = Color(0xFFF5C518);
  static const classLongitudinal = Color(0xFF7DD3FC);
  static const classTransverse = Color(0xFFFB923C);
  static const classAlligator = Color(0xFFF0ABFC);
}

/// Spacing scale (4-point grid), radii and breakpoints used across the app.
abstract final class Space {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 20.0;
  static const xxl = 24.0;
  static const xxxl = 32.0;
}

abstract final class Radii {
  static const sm = 8.0;
  static const md = 10.0;
  static const lg = 12.0;
  static const xl = 16.0;
  static const pill = 999.0;
}

/// Breakpoints match the React app's Tailwind ones: `sm` 640, `md` 768, `lg` 1024.
abstract final class Breakpoints {
  static const sm = 640.0;
  static const md = 768.0;
  static const lg = 1024.0;
  static const xl = 1280.0;
}

Color detectionColor(String className) => switch (className) {
  'pothole' => Palette.classPothole,
  'longitudinal_crack' => Palette.classLongitudinal,
  'transverse_crack' => Palette.classTransverse,
  'alligator_crack' => Palette.classAlligator,
  _ => Palette.white,
};
