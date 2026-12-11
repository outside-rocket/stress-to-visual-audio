import 'package:material_ui/material_ui.dart';

import '../models/biometric_snapshot.dart';

/// Evidence-based color palette interpolated continuously along `t` in [0.0, 1.0]
/// across both Light (Day) and Dark (Night) ambient polarity modes.
///
/// Light Mode (Day / Bright Room):
/// - `0.0` (Calm): Soft Sage (`#E8F3EE` bg, `#FFFFFF` card, `#1B4332` fg)
/// - `0.5` (Moderate): Desaturated Sky Blue (`#DCEBF7` bg, `#F5FAFF` card, `#1D3557` fg)
/// - `1.0` (Stressed): Deep Muted Teal (`#0F2933` bg, `#183A4A` card, `#90E0EF` fg)
///
/// Dark Mode (Night / Dim Room):
/// - `0.0` (Calm): Deep Forest Sage (`#0E1F1A` bg, `#152E27` card, `#A7D7C5` fg)
/// - `0.5` (Moderate): Deep Slate Blue (`#0F1D2C` bg, `#172B40` card, `#93C5FD` fg)
/// - `1.0` (Stressed): Abyssal Muted Teal (`#071419` bg, `#0E232B` card, `#67E8F9` fg)
///
/// Strictly avoids red/orange hues across the entire continuum (Gerard, 1958).
@immutable
class AdaptivePalette {
  const AdaptivePalette({
    required this.normalizedScore,
    required this.background,
    required this.card,
    required this.translucentCard,
    required this.translucentBar,
    required this.ambientBackdropGlow,
    required this.textAccent,
    required this.bodyText,
    required this.mutedText,
    required this.pillBackground,
    required this.border,
  });

  final double normalizedScore;
  final Color background;
  final Color card;
  final Color translucentCard;
  final Color translucentBar;
  final Color ambientBackdropGlow;
  final Color textAccent;
  final Color bodyText;
  final Color mutedText;
  final Color pillBackground;
  final Color border;

  // Light Mode (Day / Bright Room)
  static const Color calmBackground = Color(0xFFE8F3EE);
  static const Color calmCard = Color(0xFFFFFFFF);
  static const Color calmTextAccent = Color(0xFF1B4332);

  static const Color moderateBackground = Color(0xFFDCEBF7);
  static const Color moderateCard = Color(0xFFF5FAFF);
  static const Color moderateTextAccent = Color(0xFF1D3557);

  static const Color stressedBackground = Color(0xFF0F2933);
  static const Color stressedCard = Color(0xFF183A4A);
  static const Color stressedTextAccent = Color(0xFF90E0EF);

  // Dark Mode (Night / Dim Room)
  static const Color darkCalmBackground = Color(0xFF0E1F1A);
  static const Color darkCalmCard = Color(0xFF152E27);
  static const Color darkCalmTextAccent = Color(0xFFA7D7C5);

  static const Color darkModerateBackground = Color(0xFF0F1D2C);
  static const Color darkModerateCard = Color(0xFF172B40);
  static const Color darkModerateTextAccent = Color(0xFF93C5FD);

  static const Color darkStressedBackground = Color(0xFF071419);
  static const Color darkStressedCard = Color(0xFF0E232B);
  static const Color darkStressedTextAccent = Color(0xFF67E8F9);

  /// Computes a continuously interpolated palette for `t = smoothedScore / 100.0`.
  ///
  /// When [darkBlend] is provided (`0.0` = Light, `1.0` = Dark), smoothly blends
  /// between Day and Night polarities without breaking the cool-hue invariant.
  factory AdaptivePalette.fromNormalizedScore(
    double t, {
    ThemePolarity polarity = ThemePolarity.light,
    double? darkBlend,
  }) {
    final clamped = t.clamp(0.0, 1.0);
    final blend =
        (darkBlend ?? (polarity == ThemePolarity.dark ? 1.0 : 0.0)).clamp(
      0.0,
      1.0,
    );

    final light = _interpolateSinglePolarity(clamped, isDark: false);
    if (blend == 0.0) return light;

    final dark = _interpolateSinglePolarity(clamped, isDark: true);
    if (blend == 1.0) return dark;

    final background = Color.lerp(light.background, dark.background, blend)!;
    final card = Color.lerp(light.card, dark.card, blend)!;
    final textAccent = Color.lerp(light.textAccent, dark.textAccent, blend)!;
    return _buildDerivedTokens(
      normalizedScore: clamped,
      background: background,
      card: card,
      textAccent: textAccent,
    );
  }

  static AdaptivePalette _interpolateSinglePolarity(
    double clamped, {
    required bool isDark,
  }) {
    final calmBg = isDark ? darkCalmBackground : calmBackground;
    final calmCd = isDark ? darkCalmCard : calmCard;
    final calmFg = isDark ? darkCalmTextAccent : calmTextAccent;

    final modBg = isDark ? darkModerateBackground : moderateBackground;
    final modCd = isDark ? darkModerateCard : moderateCard;
    final modFg = isDark ? darkModerateTextAccent : moderateTextAccent;

    final strBg = isDark ? darkStressedBackground : stressedBackground;
    final strCd = isDark ? darkStressedCard : stressedCard;
    final strFg = isDark ? darkStressedTextAccent : stressedTextAccent;

    final Color background;
    final Color card;
    final Color textAccent;

    if (clamped <= 0.5) {
      final localT = clamped / 0.5;
      background = Color.lerp(calmBg, modBg, localT)!;
      card = Color.lerp(calmCd, modCd, localT)!;
      textAccent = Color.lerp(calmFg, modFg, localT)!;
    } else {
      final localT = (clamped - 0.5) / 0.5;
      background = Color.lerp(modBg, strBg, localT)!;
      card = Color.lerp(modCd, strCd, localT)!;
      textAccent = Color.lerp(modFg, strFg, localT)!;
    }

    return _buildDerivedTokens(
      normalizedScore: clamped,
      background: background,
      card: card,
      textAccent: textAccent,
    );
  }

  static AdaptivePalette _buildDerivedTokens({
    required double normalizedScore,
    required Color background,
    required Color card,
    required Color textAccent,
  }) {
    final isDarkCard = card.computeLuminance() < 0.32;
    final bodyText = isDarkCard
        ? Color.lerp(const Color(0xFFD8F3F8), textAccent, 0.45)!
        : textAccent;
    final mutedText = bodyText.withValues(alpha: 0.74);
    final pillBackground = isDarkCard
        ? textAccent.withValues(alpha: 0.14)
        : textAccent.withValues(alpha: 0.09);
    // Keep section borders strictly darker than the card interior across both
    // Light and Dark modes using zero-red/orange cool shadows.
    final border = isDarkCard
        ? Color.lerp(card, const Color(0xFF020709), 0.72)!
        : Color.lerp(card, textAccent, 0.34)!;
    final translucentCard = card.withValues(alpha: isDarkCard ? 0.78 : 0.84);
    final translucentBar = card.withValues(alpha: isDarkCard ? 0.84 : 0.88);
    // Keep Light Mode bright Soft Sage / Sky Blue without grey-teal washout,
    // while giving Dark Mode subtle state-distinct sage/blue/teal depth.
    final isLightBackground = background.computeLuminance() >= 0.32;
    final ambientBackdropGlow = isLightBackground
        ? Color.lerp(background, const Color(0xFFFFFFFF), 0.42)!
        : Color.lerp(background, textAccent, 0.16)!;

    return AdaptivePalette(
      normalizedScore: normalizedScore,
      background: background,
      card: card,
      translucentCard: translucentCard,
      translucentBar: translucentBar,
      ambientBackdropGlow: ambientBackdropGlow,
      textAccent: textAccent,
      bodyText: bodyText,
      mutedText: mutedText,
      pillBackground: pillBackground,
      border: border,
    );
  }

  Brightness get brightness =>
      background.computeLuminance() < 0.32 ? Brightness.dark : Brightness.light;
}
