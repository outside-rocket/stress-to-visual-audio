import 'package:material_ui/material_ui.dart';

import '../../models/biometric_snapshot.dart';
import '../../theme/adaptive_palette.dart';
import '../../theme/adaptive_typography.dart';
import 'frosted_surface.dart';

/// Displays the current adaptive stress state, auditory intervention,
/// dwell-timer stabilization progress, and peer-reviewed clinical basis.
class AdaptiveStateCard extends StatelessWidget {
  const AdaptiveStateCard({
    super.key,
    required this.palette,
    required this.evaluation,
    required this.polarity,
    required this.isCrossfading,
    required this.isSilentFallback,
    required this.audioStatusMessage,
  });

  final AdaptivePalette palette;
  final BioAdaptiveEvaluation evaluation;
  final ThemePolarity polarity;
  final bool isCrossfading;
  final bool isSilentFallback;
  final String? audioStatusMessage;

  @override
  Widget build(BuildContext context) {
    final state = evaluation.activeState;
    final pending = evaluation.pendingCandidate;

    return FrostedSurface(
      palette: palette,
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: palette.pillBackground,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(
                  'ACTIVE INTERVENTION · BAND ${state.scoreBand}',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: palette.bodyText,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                      ),
                ),
              ),
              Icon(
                _iconForState(state),
                color: palette.textAccent,
                size: 22,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            state.label,
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  color: palette.bodyText,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.5,
                ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.music_note_rounded,
                  size: 16, color: palette.textAccent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  state.audioTitle,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: palette.bodyText,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${state.clinicalBasis} (${state.citation})',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: palette.mutedText,
                  height: 1.4,
                ),
          ),
          const SizedBox(height: 6),
          Text(
            'Polarity · ${polarity.shortLabel} (${polarity.environmentLabel}): ${polarity.rationale}',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: palette.mutedText,
                  height: 1.35,
                ),
          ),
          if (pending != null) ...[
            const SizedBox(height: 14),
            _StatusBanner(
              palette: palette,
              icon: Icons.hourglass_bottom_rounded,
              text:
                  'Stabilizing ${pending.label}: holding ${evaluation.dwellRemainingSeconds}s before audio crossfade',
              progress: evaluation.dwellProgress,
            ),
          ],
          if (isCrossfading) ...[
            const SizedBox(height: 10),
            _StatusBanner(
              palette: palette,
              icon: Icons.swap_horiz_rounded,
              text: 'Crossfading dual-deck audio (3.0s smooth ramp)...',
            ),
          ],
          if (isSilentFallback && audioStatusMessage != null) ...[
            const SizedBox(height: 10),
            _StatusBanner(
              palette: palette,
              icon: Icons.info_outline_rounded,
              text: audioStatusMessage!,
            ),
          ],
        ],
      ),
    );
  }

  IconData _iconForState(AdaptiveStressState state) {
    switch (state) {
      case AdaptiveStressState.calm:
        return Icons.spa_rounded;
      case AdaptiveStressState.moderate:
        return Icons.water_drop_rounded;
      case AdaptiveStressState.stressed:
        return Icons.waves_rounded;
    }
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({
    required this.palette,
    required this.icon,
    required this.text,
    this.progress,
  });

  final AdaptivePalette palette;
  final IconData icon;
  final String text;
  final double? progress;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: palette.pillBackground,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: palette.textAccent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  style: AdaptiveTypography.biometricNumber(
                    Theme.of(context).textTheme.labelMedium,
                    color: palette.bodyText,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (progress != null) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(7),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 5,
                backgroundColor: palette.border,
                valueColor: AlwaysStoppedAnimation<Color>(palette.textAccent),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
