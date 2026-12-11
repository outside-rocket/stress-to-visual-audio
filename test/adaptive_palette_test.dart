import 'package:flutter_test/flutter_test.dart';
import 'package:mestra/models/biometric_snapshot.dart';
import 'package:mestra/theme/adaptive_palette.dart';

void main() {
  group('AdaptivePalette', () {
    test('matches exact Light Mode clinical endpoint colors at 0.0, 0.5, 1.0',
        () {
      final calm = AdaptivePalette.fromNormalizedScore(0.0);
      expect(calm.background, AdaptivePalette.calmBackground);
      expect(calm.card, AdaptivePalette.calmCard);
      expect(calm.textAccent, AdaptivePalette.calmTextAccent);

      final moderate = AdaptivePalette.fromNormalizedScore(0.5);
      expect(moderate.background, AdaptivePalette.moderateBackground);
      expect(moderate.card, AdaptivePalette.moderateCard);
      expect(moderate.textAccent, AdaptivePalette.moderateTextAccent);

      final stressed = AdaptivePalette.fromNormalizedScore(1.0);
      expect(stressed.background, AdaptivePalette.stressedBackground);
      expect(stressed.card, AdaptivePalette.stressedCard);
      expect(stressed.textAccent, AdaptivePalette.stressedTextAccent);
    });

    test('matches exact Dark Mode clinical endpoint colors at 0.0, 0.5, 1.0',
        () {
      final calm = AdaptivePalette.fromNormalizedScore(
        0.0,
        polarity: ThemePolarity.dark,
      );
      expect(calm.background, AdaptivePalette.darkCalmBackground);
      expect(calm.card, AdaptivePalette.darkCalmCard);
      expect(calm.textAccent, AdaptivePalette.darkCalmTextAccent);

      final moderate = AdaptivePalette.fromNormalizedScore(
        0.5,
        polarity: ThemePolarity.dark,
      );
      expect(moderate.background, AdaptivePalette.darkModerateBackground);
      expect(moderate.card, AdaptivePalette.darkModerateCard);
      expect(moderate.textAccent, AdaptivePalette.darkModerateTextAccent);

      final stressed = AdaptivePalette.fromNormalizedScore(
        1.0,
        polarity: ThemePolarity.dark,
      );
      expect(stressed.background, AdaptivePalette.darkStressedBackground);
      expect(stressed.card, AdaptivePalette.darkStressedCard);
      expect(stressed.textAccent, AdaptivePalette.darkStressedTextAccent);
    });

    test(
        'contains zero red or orange dominance across Light, Dark, and blended spectrums',
        () {
      for (final blend in [0.0, 0.5, 1.0]) {
        for (var i = 0; i <= 100; i++) {
          final palette = AdaptivePalette.fromNormalizedScore(
            i / 100.0,
            darkBlend: blend,
          );
          for (final color in [
            palette.background,
            palette.card,
            palette.translucentCard,
            palette.translucentBar,
            palette.ambientBackdropGlow,
            palette.textAccent,
            palette.bodyText,
            palette.border,
          ]) {
            final r = (color.r * 255).round();
            final g = (color.g * 255).round();
            final b = (color.b * 255).round();
            expect(
              r <= g || r <= b,
              isTrue,
              reason:
                  'Unexpected warm hue at t=${i / 100.0}, blend=$blend: ($r,$g,$b)',
            );
          }
          expect(
            palette.border.computeLuminance(),
            lessThan(palette.card.computeLuminance()),
            reason:
                'Border should be darker than card interior at t=${i / 100.0}, blend=$blend',
          );
        }
      }
    });
  });
}
