import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/biometric_snapshot.dart';
import '../services/audio_crossfader.dart';
import '../services/bio_state_engine.dart';
import '../theme/adaptive_palette.dart';
import '../theme/adaptive_typography.dart';
import 'widgets/adaptive_palette_builder.dart';
import 'widgets/frosted_surface.dart';

/// Dedicated Info (`!`) page presenting Day / Week / Month statistical insights,
/// biometric pipeline formulas, and peer-reviewed scientific citations.
class InfoScreen extends StatelessWidget {
  const InfoScreen({
    super.key,
    required this.engine,
    required this.crossfader,
  });

  final BioStateEngine engine;
  final AudioCrossfader crossfader;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[engine, crossfader]),
      builder: (context, _) {
        final evaluation = engine.evaluation;
        final polarity = engine.polarity;
        final dayStats = engine.statsForRange(HistoryRange.day);
        final weekStats = engine.statsForRange(HistoryRange.week);
        final monthStats = engine.statsForRange(HistoryRange.month);

        return AdaptivePaletteBuilder(
          smoothedScore: evaluation.smoothedScore,
          polarity: polarity,
          builder: (context, palette) {
            final overlayStyle = palette.brightness == Brightness.dark
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark;

            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: overlayStyle,
              child: Scaffold(
                backgroundColor: palette.background,
                appBar: AppBar(
                  backgroundColor: Colors.transparent,
                  elevation: 0,
                  scrolledUnderElevation: 0,
                  foregroundColor: palette.bodyText,
                  title: Text(
                    'Stats & Scientific Basis',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: palette.bodyText,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                body: AdaptiveBackdrop(
                  palette: palette,
                  child: SafeArea(
                    top: false,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _StatsSummaryCard(
                            palette: palette,
                            polarity: polarity,
                            isMuted: crossfader.isMuted,
                            totalSamples: engine.allHistory.length,
                            dayStats: dayStats,
                            weekStats: weekStats,
                            monthStats: monthStats,
                          ),
                          const SizedBox(height: 14),
                          _PipelineMathCard(palette: palette),
                          const SizedBox(height: 14),
                          _ResearchBasisCard(palette: palette),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _StatsSummaryCard extends StatelessWidget {
  const _StatsSummaryCard({
    required this.palette,
    required this.polarity,
    required this.isMuted,
    required this.totalSamples,
    required this.dayStats,
    required this.weekStats,
    required this.monthStats,
  });

  final AdaptivePalette palette;
  final ThemePolarity polarity;
  final bool isMuted;
  final int totalSamples;
  final HistoryStatistics dayStats;
  final HistoryStatistics weekStats;
  final HistoryStatistics monthStats;

  @override
  Widget build(BuildContext context) {
    return FrostedSurface(
      palette: palette,
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.insights_rounded, size: 18, color: palette.textAccent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Stored Biometric Statistics',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: palette.bodyText,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              Text(
                '$totalSamples pts',
                style: AdaptiveTypography.biometricNumber(
                  Theme.of(context).textTheme.labelMedium,
                  color: palette.textAccent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Saved Polarity: ${polarity.shortLabel} · Audio: ${isMuted ? "Muted" : "Active"}',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: palette.mutedText,
                ),
          ),
          const SizedBox(height: 12),
          _PeriodRow(palette: palette, stats: dayStats),
          const SizedBox(height: 10),
          _PeriodRow(palette: palette, stats: weekStats),
          const SizedBox(height: 10),
          _PeriodRow(palette: palette, stats: monthStats),
        ],
      ),
    );
  }
}

class _PeriodRow extends StatelessWidget {
  const _PeriodRow({
    required this.palette,
    required this.stats,
  });

  final AdaptivePalette palette;
  final HistoryStatistics stats;

  @override
  Widget build(BuildContext context) {
    final hasData = stats.sampleCount > 0;
    final avgText = hasData ? stats.avgScore.toStringAsFixed(1) : '--';
    final rangeText = hasData
        ? '${stats.minScore.toStringAsFixed(0)}–${stats.maxScore.toStringAsFixed(0)}'
        : '--';
    final hrText =
        hasData && stats.avgHeartRate > 0 ? '${stats.avgHeartRate.round()} BPM' : '--';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.pillBackground,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${stats.range.label} (${stats.range.subtitle})',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: palette.bodyText,
                      fontWeight: FontWeight.w700,
                    ),
              ),
              Text(
                '${stats.sampleCount} samples',
                style: AdaptiveTypography.biometricNumber(
                  Theme.of(context).textTheme.labelSmall,
                  color: palette.mutedText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _MetricMini(
                  palette: palette,
                  label: 'Avg Load',
                  value: avgText,
                ),
              ),
              Expanded(
                child: _MetricMini(
                  palette: palette,
                  label: 'Min–Max',
                  value: rangeText,
                ),
              ),
              Expanded(
                child: _MetricMini(
                  palette: palette,
                  label: 'Avg HR',
                  value: hrText,
                ),
              ),
            ],
          ),
          if (hasData) ...[
            const SizedBox(height: 8),
            Text(
              'Calm ${stats.calmPercent.toStringAsFixed(0)}% · Moderate ${stats.moderatePercent.toStringAsFixed(0)}% · Stressed ${stats.stressedPercent.toStringAsFixed(0)}%',
              style: AdaptiveTypography.biometricNumber(
                Theme.of(context).textTheme.bodySmall,
                color: palette.mutedText,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MetricMini extends StatelessWidget {
  const _MetricMini({
    required this.palette,
    required this.label,
    required this.value,
  });

  final AdaptivePalette palette;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: palette.mutedText,
              ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: AdaptiveTypography.biometricNumber(
            Theme.of(context).textTheme.labelLarge,
            color: palette.bodyText,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _PipelineMathCard extends StatelessWidget {
  const _PipelineMathCard({required this.palette});

  final AdaptivePalette palette;

  @override
  Widget build(BuildContext context) {
    const items = <(String, String)>[
      (
        '15-Min SpO2 Freshness Gate',
        'Manual watch SpO2 readings remain valid for 15 minutes; stale values display "-- % (Expired)" and are excluded from stress scoring.',
      ),
      (
        'Composite Stress Score (0–100)',
        'H_norm = clamp((HR - 60) / 55 * 100, 0, 100). Hypoxia penalty = (96 - SpO2) * 8 when fresh and < 96%. Dual-source: 0.60 * WatchStress + 0.40 * H_norm + O_pen (or H_norm + O_pen fallback).',
      ),
      (
        'Anti-Flicker EMA + Hysteresis + Dwell',
        'EMA smoothing (alpha = 0.25), asymmetric hysteresis bands (42/36 and 68/62), and a continuous 10-second dwell timer prevent boundary oscillation before 3.0s dual-deck crossfading.',
      ),
    ];

    return FrostedSurface(
      palette: palette,
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.functions_rounded,
                  size: 18, color: palette.textAccent),
              const SizedBox(width: 8),
              Text(
                'How Stats & Scores Are Computed',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: palette.bodyText,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < items.length; i++) ...[
            Text(
              items[i].$1,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: palette.bodyText,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 3),
            Text(
              items[i].$2,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: palette.mutedText,
                    height: 1.4,
                  ),
            ),
            if (i < items.length - 1) const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

class _ResearchBasisCard extends StatelessWidget {
  const _ResearchBasisCard({required this.palette});

  final AdaptivePalette palette;

  @override
  Widget build(BuildContext context) {
    const studies = <(String, String)>[
      (
        'Chromatic Equilibrium & Arousal Reduction',
        'Al-Ayash et al. (2016) & Abbas et al. (2006): Soft sage greens preserve parasympathetic calm; desaturated short-wavelength blues reduce heart rate and autonomic arousal.',
      ),
      (
        'Zero Red/Orange Avoidance',
        'Gerard (1958): High-stress state transitions into low-luminance muted teal (#0F2933 / #071419) with zero red or orange hues to prevent sympathetic stimulation.',
      ),
      (
        'Auditory Beat Stimulation (ABS)',
        'Mullen et al. (2026, PLOS Mental Health): Low-frequency ABS (~60 BPM) significantly lowers somatic and cognitive state anxiety, delivered via 3.0s gapless crossfades.',
      ),
      (
        'Ambient Theme Polarity',
        'Piepenbrock et al. (2014) & Xie et al. (2021): Light (Day) positive polarity supports daytime visual acuity; Dark (Night) negative polarity lowers nocturnal glare and eye strain.',
      ),
      (
        'Low-Strain Ergonomic Typography',
        'Lexend (Shaver-Troup & Jockin) widens spacing to reduce crowding; Atkinson Hyperlegible Next (Braille Institute) uses tabular numerals (tnum) to eliminate BPM jitter; Plus Jakarta Sans softens headings.',
      ),
    ];

    return FrostedSurface(
      palette: palette,
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.menu_book_rounded,
                  size: 18, color: palette.textAccent),
              const SizedBox(width: 8),
              Text(
                'Scientific Certification & Citations',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: palette.bodyText,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < studies.length; i++) ...[
            Text(
              studies[i].$1,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: palette.bodyText,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 3),
            Text(
              studies[i].$2,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: palette.mutedText,
                    height: 1.4,
                  ),
            ),
            if (i < studies.length - 1) const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}
