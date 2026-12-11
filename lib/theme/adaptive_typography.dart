import 'package:material_ui/material_ui.dart';

/// Calm, low-strain typography system using bundled SIL Open Font License fonts:
/// - **Lexend**: Primary UI & body text (wider inter-letter spacing reduces visual crowding).
/// - **Plus Jakarta Sans**: Headings & mood state cards (soft, balanced geometric curves).
/// - **Atkinson Hyperlegible Next**: Live biometric numbers with tabular figures (`tnum`)
///   to eliminate digit ambiguity and horizontal number jitter.
class AdaptiveTypography {
  const AdaptiveTypography._();

  static const String bodyFamily = 'Lexend';
  static const String headingFamily = 'PlusJakartaSans';
  static const String biometricFamily = 'AtkinsonHyperlegibleNext';

  /// Builds a calm [TextTheme] pairing [PlusJakartaSans] for headings/titles
  /// and [Lexend] for body and UI labels.
  static TextTheme buildTextTheme(TextTheme base) {
    final lexend = base.apply(fontFamily: bodyFamily);
    return lexend.copyWith(
      displayLarge: lexend.displayLarge?.copyWith(fontFamily: headingFamily),
      displayMedium: lexend.displayMedium?.copyWith(fontFamily: headingFamily),
      displaySmall: lexend.displaySmall?.copyWith(fontFamily: headingFamily),
      headlineLarge: lexend.headlineLarge?.copyWith(fontFamily: headingFamily),
      headlineMedium: lexend.headlineMedium?.copyWith(fontFamily: headingFamily),
      headlineSmall: lexend.headlineSmall?.copyWith(fontFamily: headingFamily),
      titleLarge: lexend.titleLarge?.copyWith(fontFamily: headingFamily),
      titleMedium: lexend.titleMedium?.copyWith(fontFamily: headingFamily),
      titleSmall: lexend.titleSmall?.copyWith(fontFamily: headingFamily),
    );
  }

  /// Applies **Atkinson Hyperlegible Next** with tabular figures (`tnum`) for
  /// live biometric numbers (HR, SpO2, Stress, Smoothed Load, Battery).
  static TextStyle biometricNumber(
    TextStyle? base, {
    Color? color,
    FontWeight? fontWeight,
  }) {
    return (base ?? const TextStyle()).copyWith(
      fontFamily: biometricFamily,
      color: color,
      fontWeight: fontWeight,
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
    );
  }
}
