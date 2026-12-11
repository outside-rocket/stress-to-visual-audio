import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/biometric_snapshot.dart';
import '../services/audio_crossfader.dart';
import '../services/bio_state_engine.dart';
import '../services/local_storage_service.dart';
import '../services/watch_ble_service.dart';
import '../theme/adaptive_palette.dart';
import 'info_screen.dart';
import 'simulator_screen.dart';
import 'widgets/adaptive_palette_builder.dart';
import 'widgets/adaptive_state_card.dart';
import 'widgets/frosted_surface.dart';
import 'widgets/metric_grid.dart';
import 'widgets/status_header.dart';
import 'widgets/stress_trend_card.dart';

/// Main bio-adaptive dashboard driving continuous 2500ms `Color.lerp`
/// transitions from the smoothed composite stress score and ambient polarity.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.bleService,
    required this.engine,
    required this.crossfader,
    this.storage,
  });

  final WatchBleService bleService;
  final BioStateEngine engine;
  final AudioCrossfader crossfader;
  final LocalStorageService? storage;

  void _openInfo(BuildContext context) {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => InfoScreen(
            engine: engine,
            crossfader: crossfader,
          ),
        ),
      ),
    );
  }

  void _openDeveloper(BuildContext context) {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SimulatorScreen(
            engine: engine,
            crossfader: crossfader,
            onMuteChanged: (muted) => unawaited(storage?.saveMuted(muted)),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[bleService, engine, crossfader]),
      builder: (context, _) {
        final evaluation = engine.evaluation;
        final polarity = engine.polarity;
        final range = engine.selectedRange;
        final samples = engine.historyForRange(range);
        final stats = engine.statsForRange(range);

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
                body: AdaptiveBackdrop(
                  palette: palette,
                  child: SafeArea(
                    child: Column(
                      children: [
                        Expanded(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                StatusHeader(
                                  palette: palette,
                                  connectionStatus: bleService.status,
                                  statusDetail: bleService.statusDetail,
                                  battery: evaluation.readings.battery,
                                  polarity: polarity,
                                  isSimulationMode: evaluation.isSimulationMode,
                                  isMuted: crossfader.isMuted,
                                  isCrossfading: crossfader.isCrossfading,
                                  onConnectionAction: () {
                                    if (bleService.status.isActive) {
                                      unawaited(bleService.disconnect());
                                    } else {
                                      unawaited(
                                          bleService.startScanAndConnect());
                                    }
                                  },
                                  onToggleMute: () {
                                    unawaited(
                                      crossfader.toggleMute(
                                        onChanged: (muted) =>
                                            unawaited(storage?.saveMuted(muted)),
                                      ),
                                    );
                                  },
                                  onTogglePolarity: engine.togglePolarity,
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
                                MetricGrid(
                                  palette: palette,
                                  evaluation: evaluation,
                                ),
                                const SizedBox(height: 14),
                                StressTrendCard(
                                  palette: palette,
                                  selectedRange: range,
                                  samples: samples,
                                  stats: stats,
                                  onRangeChanged: engine.setSelectedRange,
                                ),
                              ],
                            ),
                          ),
                        ),
                        _BottomUtilityBar(
                          palette: palette,
                          isPlaying: crossfader.isPlaying &&
                              !crossfader.isUserPaused,
                          onOpenInfo: () => _openInfo(context),
                          onOpenDeveloper: () => _openDeveloper(context),
                          onTogglePlayPause: () =>
                              unawaited(crossfader.togglePlayPause()),
                        ),
                      ],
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

/// Translucent bottom taskbar anchored with Info (`!`) and Developer (flask)
/// on the left, and adaptive audio Play / Pause on the right.
class _BottomUtilityBar extends StatelessWidget {
  const _BottomUtilityBar({
    required this.palette,
    required this.isPlaying,
    required this.onOpenInfo,
    required this.onOpenDeveloper,
    required this.onTogglePlayPause,
  });

  final AdaptivePalette palette;
  final bool isPlaying;
  final VoidCallback onOpenInfo;
  final VoidCallback onOpenDeveloper;
  final VoidCallback onTogglePlayPause;

  @override
  Widget build(BuildContext context) {
    return FrostedSurface(
      palette: palette,
      topBorderOnly: true,
      color: palette.translucentBar,
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
      child: Row(
        children: [
          _BottomIconButton(
            key: const Key('nav_info_button'),
            palette: palette,
            tooltip: 'Info & Stats',
            semanticLabel: 'Info',
            onPressed: onOpenInfo,
            icon: Container(
              width: 20,
              height: 20,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: palette.textAccent, width: 1.5),
              ),
              child: Text(
                '!',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: palette.textAccent,
                      fontWeight: FontWeight.w800,
                      height: 1.0,
                    ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          _BottomIconButton(
            key: const Key('nav_developer_button'),
            palette: palette,
            tooltip: 'Developer & Simulator',
            semanticLabel: 'Developer',
            onPressed: onOpenDeveloper,
            icon: Icon(
              Icons.science_outlined,
              size: 20,
              color: palette.textAccent,
            ),
          ),
          const Spacer(),
          Semantics(
            button: true,
            label: isPlaying ? 'Pause Adaptive Audio' : 'Play Adaptive Audio',
            child: Tooltip(
              message: isPlaying ? 'Pause Adaptive Audio' : 'Play Adaptive Audio',
              child: InkWell(
                key: const Key('audio_play_pause_button'),
                onTap: onTogglePlayPause,
                borderRadius: BorderRadius.circular(7),
                child: FrostedSurface(
                  palette: palette,
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  alignment: Alignment.center,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        size: 19,
                        color: palette.textAccent,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isPlaying ? 'Pause' : 'Play',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: palette.bodyText,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BottomIconButton extends StatelessWidget {
  const _BottomIconButton({
    super.key,
    required this.palette,
    required this.tooltip,
    required this.semanticLabel,
    required this.onPressed,
    required this.icon,
  });

  final AdaptivePalette palette;
  final String tooltip;
  final String semanticLabel;
  final VoidCallback onPressed;
  final Widget icon;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(7),
          child: FrostedSurface(
            palette: palette,
            width: 44,
            height: 40,
            alignment: Alignment.center,
            child: icon,
          ),
        ),
      ),
    );
  }
}
