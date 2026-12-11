import 'package:material_ui/material_ui.dart';

import '../../models/biometric_snapshot.dart';
import '../../theme/adaptive_palette.dart';
import '../../theme/adaptive_typography.dart';
import 'frosted_surface.dart';

/// 2x2 biometric telemetry grid displaying Heart Rate, Watch Stress Index,
/// SpO2 with 15-minute TTL freshness badge, and Smoothed Load Score.
class MetricGrid extends StatelessWidget {
  const MetricGrid({
    super.key,
    required this.palette,
    required this.evaluation,
  });

  final AdaptivePalette palette;
  final BioAdaptiveEvaluation evaluation;

  @override
  Widget build(BuildContext context) {
    final readings = evaluation.readings;
    final hrValue =
        readings.heartRate > 0 ? '${readings.heartRate} BPM' : '-- BPM';
    final stressValue = readings.watchStress > 0
        ? '${readings.watchStress} / 100'
        : '-- (HR Fallback)';

    final spo2Subtitle = evaluation.isSpo2Fresh &&
            evaluation.spo2RemainingTtl != null
        ? 'Fresh · ${_formatTtl(evaluation.spo2RemainingTtl!)} left'
        : 'Excluded (>15m TTL)';

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _MetricTile(
                palette: palette,
                icon: Icons.favorite_outline_rounded,
                label: 'Heart Rate',
                value: hrValue,
                subtitle:
                    'HR Load: ${evaluation.hrNorm.toStringAsFixed(0)} / 100',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _MetricTile(
                palette: palette,
                icon: Icons.psychology_alt_outlined,
                label: 'Stress Index',
                value: stressValue,
                subtitle: evaluation.usedHrFallback
                    ? '100% HR-only weight'
                    : '60% Watch + 40% HR',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _MetricTile(
                palette: palette,
                icon: Icons.air_rounded,
                label: 'SpO2 Saturation',
                value: evaluation.spo2DisplayText,
                subtitle: spo2Subtitle,
                badgeText: evaluation.isSpo2Fresh ? 'VALID' : 'EXPIRED',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _MetricTile(
                palette: palette,
                icon: Icons.analytics_outlined,
                label: 'Smoothed Load',
                value: evaluation.smoothedScore.toStringAsFixed(1),
                subtitle:
                    'Raw: ${evaluation.rawScore.toStringAsFixed(1)} · EMA α=0.25',
                progress: (evaluation.smoothedScore / 100.0).clamp(0.0, 1.0),
              ),
            ),
          ],
        ),
      ],
    );
  }

  String _formatTtl(Duration duration) {
    final mins = duration.inMinutes;
    final secs = duration.inSeconds % 60;
    return '${mins}m ${secs.toString().padLeft(2, '0')}s';
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.palette,
    required this.icon,
    required this.label,
    required this.value,
    required this.subtitle,
    this.badgeText,
    this.progress,
  });

  final AdaptivePalette palette;
  final IconData icon;
  final String label;
  final String value;
  final String subtitle;
  final String? badgeText;
  final double? progress;

  @override
  Widget build(BuildContext context) {
    return FrostedSurface(
      palette: palette,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: palette.textAccent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: palette.mutedText,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
              if (badgeText != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: palette.pillBackground,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Text(
                    badgeText!,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: palette.bodyText,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: AdaptiveTypography.biometricNumber(
                Theme.of(context).textTheme.titleLarge,
                color: palette.bodyText,
                fontWeight: FontWeight.w700,
              ).copyWith(letterSpacing: -0.3),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AdaptiveTypography.biometricNumber(
              Theme.of(context).textTheme.bodySmall,
              color: palette.mutedText,
            ),
          ),
          if (progress != null) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(7),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 4,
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
