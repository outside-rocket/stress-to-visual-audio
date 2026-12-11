import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/biometric_snapshot.dart';
import '../services/audio_crossfader.dart';
import '../services/bio_state_engine.dart';
import '../theme/adaptive_palette.dart';
import '../theme/adaptive_typography.dart';
import 'widgets/adaptive_palette_builder.dart';
import 'widgets/adaptive_state_card.dart';
import 'widgets/frosted_surface.dart';

/// Dedicated Evaluator Simulator screen navigated from the main dashboard.
///
/// Allows evaluators to test biometric fusion (HR, Watch Stress, SpO2),
/// >15-minute SpO2 expiry, 10-second dwell + 3-second audio crossfade, and
/// Theme Polarity (Light Day / Dark Night) while observing the live color glide.
class SimulatorScreen extends StatelessWidget {
  const SimulatorScreen({
    super.key,
    required this.engine,
    required this.crossfader,
    this.onMuteChanged,
  });

  final BioStateEngine engine;
  final AudioCrossfader crossfader;
  final void Function(bool muted)? onMuteChanged;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[engine, crossfader]),
      builder: (context, _) {
        final evaluation = engine.evaluation;
        final polarity = engine.polarity;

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
                    'Developer & Simulator',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: palette.bodyText,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  actions: [
                    IconButton(
                      tooltip: crossfader.isMuted
                          ? 'Unmute Adaptive Audio'
                          : 'Mute Adaptive Audio',
                      onPressed: () => unawaited(
                        crossfader.toggleMute(onChanged: onMuteChanged),
                      ),
                      icon: Icon(
                        crossfader.isMuted
                            ? Icons.volume_off_rounded
                            : Icons.volume_up_rounded,
                        color: palette.textAccent,
                      ),
                    ),
                  ],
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
                          _SimulationToggleCard(
                            palette: palette,
                            isSimulationMode: engine.isSimulationMode,
                            evaluation: evaluation,
                            onToggleSimulation: engine.setSimulationMode,
                          ),
                          const SizedBox(height: 14),
                          _PolarityCard(
                            palette: palette,
                            polarity: polarity,
                            onChanged: engine.setPolarity,
                          ),
                          const SizedBox(height: 14),
                          _BiometricControlsCard(
                            palette: palette,
                            engine: engine,
                          ),
                          const SizedBox(height: 14),
                          AdaptiveStateCard(
                            palette: palette,
                            evaluation: evaluation,
                            polarity: polarity,
                            isCrossfading: crossfader.isCrossfading,
                            isSilentFallback: crossfader.isSilentFallback,
                            audioStatusMessage: crossfader.statusMessage,
                          ),
                          const SizedBox(height: 14),
                          _LocalStorageCard(
                            palette: palette,
                            engine: engine,
                            isMuted: crossfader.isMuted,
                          ),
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

class _SimulationToggleCard extends StatelessWidget {
  const _SimulationToggleCard({
    required this.palette,
    required this.isSimulationMode,
    required this.evaluation,
    required this.onToggleSimulation,
  });

  final AdaptivePalette palette;
  final bool isSimulationMode;
  final BioAdaptiveEvaluation evaluation;
  final ValueChanged<bool> onToggleSimulation;

  @override
  Widget build(BuildContext context) {
    return FrostedSurface(
      palette: palette,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.science_outlined, size: 20, color: palette.textAccent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Evaluator Simulation Mode',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: palette.bodyText,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              Switch.adaptive(
                value: isSimulationMode,
                activeThumbColor: palette.textAccent,
                onChanged: onToggleSimulation,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            isSimulationMode
                ? 'Overriding live BLE telemetry. Smoothed Load: ${evaluation.smoothedScore.toStringAsFixed(1)} (Raw: ${evaluation.rawScore.toStringAsFixed(1)}) · SpO2: ${evaluation.spo2DisplayText}'
                : 'Enable to override live watch readings and test color glide, 10s dwell, 3s audio crossfade, and >15m SpO2 expiry.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: palette.mutedText,
                  height: 1.35,
                ),
          ),
        ],
      ),
    );
  }
}

class _PolarityCard extends StatelessWidget {
  const _PolarityCard({
    required this.palette,
    required this.polarity,
    required this.onChanged,
  });

  final AdaptivePalette palette;
  final ThemePolarity polarity;
  final ValueChanged<ThemePolarity> onChanged;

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
              Icon(
                polarity == ThemePolarity.dark
                    ? Icons.dark_mode_rounded
                    : Icons.light_mode_rounded,
                size: 18,
                color: palette.textAccent,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Theme Polarity (Ambient Lighting)',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: palette.bodyText,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _PolarityOption(
                  palette: palette,
                  icon: Icons.light_mode_rounded,
                  title: 'Light (Day)',
                  subtitle: 'Bright Room',
                  selected: polarity == ThemePolarity.light,
                  onTap: () => onChanged(ThemePolarity.light),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _PolarityOption(
                  palette: palette,
                  icon: Icons.dark_mode_rounded,
                  title: 'Dark (Night)',
                  subtitle: 'Dim Room',
                  selected: polarity == ThemePolarity.dark,
                  onTap: () => onChanged(ThemePolarity.dark),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            polarity.rationale,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: palette.mutedText,
                  height: 1.35,
                ),
          ),
        ],
      ),
    );
  }
}

class _PolarityOption extends StatelessWidget {
  const _PolarityOption({
    required this.palette,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final AdaptivePalette palette;
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(7),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? palette.pillBackground : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
          border: Border.all(
            color: selected ? palette.textAccent : palette.border,
            width: selected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: palette.textAccent),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: palette.bodyText,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: palette.mutedText,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BiometricControlsCard extends StatelessWidget {
  const _BiometricControlsCard({
    required this.palette,
    required this.engine,
  });

  final AdaptivePalette palette;
  final BioStateEngine engine;

  @override
  Widget build(BuildContext context) {
    final enabled = engine.isSimulationMode;

    return FrostedSurface(
      palette: palette,
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Physiological Presets & Overrides',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: palette.bodyText,
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _PresetChip(
                palette: palette,
                label: 'Calm',
                onTap: () => engine.applySimulationPreset(
                  heartRate: 64,
                  watchStress: 18,
                  spo2: 98,
                ),
              ),
              _PresetChip(
                palette: palette,
                label: 'Moderate',
                onTap: () => engine.applySimulationPreset(
                  heartRate: 85,
                  watchStress: 52,
                  spo2: 97,
                ),
              ),
              _PresetChip(
                palette: palette,
                label: 'High Stress',
                onTap: () => engine.applySimulationPreset(
                  heartRate: 110,
                  watchStress: 84,
                  spo2: 96,
                ),
              ),
              _PresetChip(
                palette: palette,
                label: 'HR Fallback',
                onTap: () => engine.applySimulationPreset(
                  heartRate: 102,
                  watchStress: 0,
                  spo2: 98,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _SliderRow(
            palette: palette,
            label: 'Heart Rate',
            valueText: '${engine.simHeartRate} BPM',
            value: engine.simHeartRate.toDouble(),
            min: 45,
            max: 150,
            divisions: 105,
            enabled: enabled,
            onChanged: (v) => engine.updateSimulation(heartRate: v.round()),
          ),
          _SliderRow(
            palette: palette,
            label: 'Watch Stress Index (0 = HR Fallback)',
            valueText: '${engine.simWatchStress}',
            value: engine.simWatchStress.toDouble(),
            min: 0,
            max: 100,
            divisions: 100,
            enabled: enabled,
            onChanged: (v) => engine.updateSimulation(watchStress: v.round()),
          ),
          _SliderRow(
            palette: palette,
            label: 'SpO2 Saturation',
            valueText: '${engine.simSpo2}%',
            value: engine.simSpo2.toDouble(),
            min: 85,
            max: 100,
            divisions: 15,
            enabled: enabled,
            onChanged: (v) => engine.updateSimulation(spo2: v.round()),
          ),
          Material(
            type: MaterialType.transparency,
            child: SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              dense: true,
              activeThumbColor: palette.textAccent,
              title: Text(
                'Simulate >15m Stale SpO2',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: palette.bodyText,
                      fontWeight: FontWeight.w600,
                    ),
              ),
              subtitle: Text(
                'Forces SpO2 expiry ("-- % (Expired)") and removes hypoxia penalty.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: palette.mutedText,
                    ),
              ),
              value: engine.simStaleSpo2,
              onChanged: enabled
                  ? (stale) =>
                      engine.updateSimulation(simulateStaleSpo2: stale)
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.palette,
    required this.label,
    required this.valueText,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.enabled,
    required this.onChanged,
  });

  final AdaptivePalette palette;
  final String label;
  final String valueText;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final bool enabled;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: enabled ? palette.bodyText : palette.mutedText,
                    fontWeight: FontWeight.w600,
                  ),
            ),
            Text(
              valueText,
              style: AdaptiveTypography.biometricNumber(
                Theme.of(context).textTheme.labelMedium,
                color: enabled ? palette.textAccent : palette.mutedText,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: palette.textAccent,
            inactiveTrackColor: palette.border,
            thumbColor: palette.textAccent,
            overlayColor: palette.textAccent.withValues(alpha: 0.14),
          ),
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            divisions: divisions,
            onChanged: enabled ? onChanged : null,
          ),
        ),
      ],
    );
  }
}

class _PresetChip extends StatelessWidget {
  const _PresetChip({
    required this.palette,
    required this.label,
    required this.onTap,
  });

  final AdaptivePalette palette;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      label: Text(label),
      onPressed: onTap,
      backgroundColor: palette.pillBackground,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(7),
        side: BorderSide(color: palette.border),
      ),
      labelStyle: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: palette.bodyText,
            fontWeight: FontWeight.w600,
          ),
    );
  }
}

class _LocalStorageCard extends StatelessWidget {
  const _LocalStorageCard({
    required this.palette,
    required this.engine,
    required this.isMuted,
  });

  final AdaptivePalette palette;
  final BioStateEngine engine;
  final bool isMuted;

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
              Icon(Icons.storage_rounded, size: 18, color: palette.textAccent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Local Storage & History',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: palette.bodyText,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              Text(
                '${engine.allHistory.length} pts',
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
            'Persists Polarity (${engine.polarity.shortLabel}), Audio (${isMuted ? "Muted" : "Unmuted"}), Range (${engine.selectedRange.label}), and up to 30 days of biometric history.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: palette.mutedText,
                  height: 1.35,
                ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: () => unawaited(engine.seedDemoHistory()),
                  style: FilledButton.styleFrom(
                    backgroundColor: palette.pillBackground,
                    foregroundColor: palette.bodyText,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(7),
                      side: BorderSide(color: palette.border),
                    ),
                  ),
                  icon: Icon(Icons.timeline_rounded,
                      size: 16, color: palette.textAccent),
                  label: const Text('Load 30d Demo'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: () => unawaited(engine.clearHistory()),
                  style: FilledButton.styleFrom(
                    backgroundColor: palette.pillBackground,
                    foregroundColor: palette.bodyText,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(7),
                      side: BorderSide(color: palette.border),
                    ),
                  ),
                  icon: Icon(Icons.delete_outline_rounded,
                      size: 16, color: palette.textAccent),
                  label: const Text('Clear History'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
