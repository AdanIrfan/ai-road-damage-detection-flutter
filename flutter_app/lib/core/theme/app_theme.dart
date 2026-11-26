import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Semantic colours. Widgets ask for meaning ("muted text", "card border") and get the right
/// Civic Ink token for light or dark mode.
@immutable
class CivicColors extends ThemeExtension<CivicColors> {
  const CivicColors({
    required this.canvas,
    required this.surface,
    required this.surfaceMuted,
    required this.border,
    required this.borderStrong,
    required this.text,
    required this.textSecondary,
    required this.textMuted,
    required this.chrome,
    required this.chromeRaised,
    required this.chromeText,
    required this.accent,
    required this.accentStrong,
    required this.accentSoft,
    required this.accentText,
    required this.road,
    required this.roadSoft,
    required this.roadText,
    required this.danger,
    required this.dangerSoft,
    required this.dangerBorder,
    required this.success,
    required this.successSoft,
    required this.successBorder,
    required this.warning,
    required this.inverse,
    required this.onInverse,
  });

  /// Page background.
  final Color canvas;

  /// Cards, inputs, sheets.
  final Color surface;

  /// Tinted blocks inside cards (notes, chips).
  final Color surfaceMuted;
  final Color border;
  final Color borderStrong;
  final Color text;
  final Color textSecondary;
  final Color textMuted;

  /// Sidebar, phone top bar and other dark chrome.
  final Color chrome;
  final Color chromeRaised;
  final Color chromeText;

  /// Cobalt for actions and focus.
  final Color accent;
  final Color accentStrong;
  final Color accentSoft;
  final Color accentText;

  /// Road-marking yellow, a small accent only.
  final Color road;
  final Color roadSoft;
  final Color roadText;
  final Color danger;
  final Color dangerSoft;
  final Color dangerBorder;
  final Color success;
  final Color successSoft;
  final Color successBorder;
  final Color warning;

  /// Strong ink blocks (selected chips, primary-on-light pills) and their text.
  final Color inverse;
  final Color onInverse;

  static const light = CivicColors(
    canvas: Palette.canvas,
    surface: Palette.white,
    surfaceMuted: Palette.canvas,
    border: Palette.ink150,
    borderStrong: Palette.ink300,
    text: Palette.ink900,
    textSecondary: Palette.ink600,
    textMuted: Palette.ink500,
    chrome: Palette.ink900,
    chromeRaised: Palette.ink800,
    chromeText: Palette.inkOnDark,
    accent: Palette.cobalt600,
    accentStrong: Palette.cobalt700,
    accentSoft: Palette.cobalt50,
    accentText: Palette.cobalt600,
    road: Palette.road400,
    roadSoft: Palette.road100,
    roadText: Palette.road900,
    danger: Palette.danger700,
    dangerSoft: Palette.danger50,
    dangerBorder: Palette.danger200,
    success: Palette.sevLow,
    successSoft: Palette.success50,
    successBorder: Palette.success200,
    warning: Palette.warning800,
    inverse: Palette.ink900,
    onInverse: Palette.white,
  );

  static const dark = CivicColors(
    canvas: Palette.ink950,
    surface: Palette.ink900,
    surfaceMuted: Palette.ink800,
    border: Palette.ink700,
    borderStrong: Palette.ink600,
    text: Color(0xFFF1F4F8),
    textSecondary: Palette.inkOnDark,
    textMuted: Palette.ink400,
    chrome: Color(0xFF070E18),
    chromeRaised: Palette.ink800,
    chromeText: Palette.inkOnDark,
    accent: Palette.cobalt500,
    accentStrong: Color(0xFF7593F4),
    accentSoft: Color(0xFF1A2A55),
    accentText: Color(0xFF8EA8F7),
    road: Palette.road400,
    roadSoft: Color(0xFF3A3205),
    roadText: Color(0xFFFBE38A),
    danger: Color(0xFFF2877C),
    dangerSoft: Color(0xFF3A1714),
    dangerBorder: Color(0xFF7A2C25),
    success: Color(0xFF4FC2B5),
    successSoft: Color(0xFF0D2E2B),
    successBorder: Color(0xFF1D5B55),
    warning: Color(0xFFF0B45E),
    inverse: Color(0xFFE7ECF3),
    onInverse: Palette.ink900,
  );

  @override
  CivicColors copyWith() => this;

  @override
  CivicColors lerp(ThemeExtension<CivicColors>? other, double t) {
    if (other is! CivicColors) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return CivicColors(
      canvas: l(canvas, other.canvas),
      surface: l(surface, other.surface),
      surfaceMuted: l(surfaceMuted, other.surfaceMuted),
      border: l(border, other.border),
      borderStrong: l(borderStrong, other.borderStrong),
      text: l(text, other.text),
      textSecondary: l(textSecondary, other.textSecondary),
      textMuted: l(textMuted, other.textMuted),
      chrome: l(chrome, other.chrome),
      chromeRaised: l(chromeRaised, other.chromeRaised),
      chromeText: l(chromeText, other.chromeText),
      accent: l(accent, other.accent),
      accentStrong: l(accentStrong, other.accentStrong),
      accentSoft: l(accentSoft, other.accentSoft),
      accentText: l(accentText, other.accentText),
      road: l(road, other.road),
      roadSoft: l(roadSoft, other.roadSoft),
      roadText: l(roadText, other.roadText),
      danger: l(danger, other.danger),
      dangerSoft: l(dangerSoft, other.dangerSoft),
      dangerBorder: l(dangerBorder, other.dangerBorder),
      success: l(success, other.success),
      successSoft: l(successSoft, other.successSoft),
      successBorder: l(successBorder, other.successBorder),
      warning: l(warning, other.warning),
      inverse: l(inverse, other.inverse),
      onInverse: l(onInverse, other.onInverse),
    );
  }
}

extension CivicTheme on BuildContext {
  CivicColors get civic => Theme.of(this).extension<CivicColors>() ?? CivicColors.light;
  TextTheme get text => Theme.of(this).textTheme;
}

const fontSans = 'PublicSans';
const fontMono = 'IBMPlexMono';

/// Monospace style for references, coordinates and scores.
TextStyle monoStyle(BuildContext context, {double size = 12, Color? color, FontWeight weight = FontWeight.w400}) =>
    TextStyle(fontFamily: fontMono, fontSize: size, color: color ?? context.civic.textMuted, fontWeight: weight, height: 1.4);

ThemeData buildTheme(Brightness brightness) {
  final c = brightness == Brightness.light ? CivicColors.light : CivicColors.dark;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: c.accent,
    onPrimary: Palette.white,
    secondary: c.inverse,
    onSecondary: c.onInverse,
    error: c.danger,
    onError: Palette.white,
    surface: c.surface,
    onSurface: c.text,
    surfaceContainerLowest: c.surface,
    surfaceContainerLow: c.canvas,
    surfaceContainer: c.surface,
    surfaceContainerHigh: c.surface,
    surfaceContainerHighest: c.surfaceMuted,
    outline: c.borderStrong,
    outlineVariant: c.border,
  );

  TextStyle t(double size, FontWeight weight, {double height = 1.35, Color? color, double spacing = 0}) =>
      TextStyle(fontFamily: fontSans, fontSize: size, fontWeight: weight, height: height, color: color ?? c.text, letterSpacing: spacing);

  final textTheme = TextTheme(
    displaySmall: t(36, FontWeight.w700, height: 1.15, spacing: -0.5),
    headlineMedium: t(28, FontWeight.w700, height: 1.2, spacing: -0.4),
    headlineSmall: t(24, FontWeight.w700, height: 1.25, spacing: -0.3),
    titleLarge: t(20, FontWeight.w700, spacing: -0.2),
    titleMedium: t(16, FontWeight.w600),
    titleSmall: t(14, FontWeight.w600),
    bodyLarge: t(16, FontWeight.w400, height: 1.5),
    bodyMedium: t(14, FontWeight.w400, height: 1.45),
    bodySmall: t(13, FontWeight.w400, height: 1.4, color: c.textMuted),
    labelLarge: t(14, FontWeight.w600),
    labelMedium: t(13, FontWeight.w600),
    labelSmall: t(11, FontWeight.w600, spacing: 0.6, color: c.textMuted),
  );

  final focusBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(Radii.sm),
    borderSide: BorderSide(color: c.accent, width: 2),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: fontSans,
    textTheme: textTheme,
    scaffoldBackgroundColor: c.canvas,
    extensions: [c],
    visualDensity: VisualDensity.standard,
    splashFactory: InkSparkle.splashFactory,
    dividerTheme: DividerThemeData(color: c.border, thickness: 1, space: 1),
    iconTheme: IconThemeData(color: c.text, size: 20),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surface,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      hintStyle: t(14, FontWeight.w400, color: c.textMuted),
      helperStyle: t(12, FontWeight.w400, color: c.textMuted),
      errorStyle: t(13, FontWeight.w400, color: c.danger),
      helperMaxLines: 3,
      errorMaxLines: 3,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.sm),
        borderSide: BorderSide(color: c.borderStrong),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.sm),
        borderSide: BorderSide(color: c.borderStrong),
      ),
      focusedBorder: focusBorder,
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.sm),
        borderSide: BorderSide(color: c.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.sm),
        borderSide: BorderSide(color: c.danger, width: 2),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.sm),
        borderSide: BorderSide(color: c.border),
      ),
    ),
    textSelectionTheme: TextSelectionThemeData(cursorColor: c.accent, selectionColor: c.accent.withValues(alpha: 0.25)),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: c.accent),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: Palette.ink900, borderRadius: BorderRadius.circular(Radii.sm)),
      textStyle: t(12, FontWeight.w500, color: Palette.white),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.xl)),
      titleTextStyle: t(18, FontWeight.w700),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.xl))),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Palette.ink900,
      contentTextStyle: t(14, FontWeight.w400, color: Palette.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.lg)),
    ),
    checkboxTheme: CheckboxThemeData(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4))),
    radioTheme: RadioThemeData(fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? c.accent : c.borderStrong)),
    popupMenuTheme: PopupMenuThemeData(
      color: c.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.lg),
        side: BorderSide(color: c.border),
      ),
      textStyle: t(14, FontWeight.w500),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.macOS: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
      },
    ),
  );
}
