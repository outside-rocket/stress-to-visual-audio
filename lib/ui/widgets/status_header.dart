import 'package:material_ui/material_ui.dart';

import '../../models/biometric_snapshot.dart';
import '../../theme/adaptive_palette.dart';
import '../../theme/adaptive_typography.dart';
import 'frosted_surface.dart';

/// Top bar showing BLE connection pill, scan/disconnect action, audio mute
/// control, and watch battery percentage.
class StatusHeader extends StatelessWidget {
  const StatusHeader({
    super.key,
    required this.palette,
    required this.connectionStatus,
    required this.statusDetail,
    required this.battery,
    required this.polarity,
    required this.isSimulationMode,
    required this.isMuted,
    required this.isCrossfading,
    required this.onConnectionAction,
    required this.onToggleMute,
    required this.onTogglePolarity,
  });

  final AdaptivePalette palette;
  final BleConnectionStatus connectionStatus;
  final String? statusDetail;
  final int? battery;
  final ThemePolarity polarity;
  final bool isSimulationMode;
  final bool isMuted;
  final bool isCrossfading;
  final VoidCallback onConnectionAction;
  final VoidCallback onToggleMute;
  final VoidCallback onTogglePolarity;

  @override
  Widget build(BuildContext context) {
    final statusLabel = isSimulationMode
        ? 'Simulation Mode'
        : connectionStatus.label;

    final statusIcon = isSimulationMode
        ? Icons.tune_rounded
        : _iconForStatus(connectionStatus);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'MeSTra',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          color: palette.bodyText,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.4,
                        ),
                  ),
                  Text(
                    'Bio-Adaptive Stress & Auditory Regulation',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: palette.mutedText,
                        ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            _PolarityButton(
              palette: palette,
              polarity: polarity,
              onPressed: onTogglePolarity,
            ),
            const SizedBox(width: 6),
            _AudioButton(
              palette: palette,
              isMuted: isMuted,
              isCrossfading: isCrossfading,
              onPressed: onToggleMute,
            ),
            const SizedBox(width: 6),
            _BatteryPill(
              palette: palette,
              battery: battery,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: FrostedSurface(
                palette: palette,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(statusIcon, size: 16, color: palette.textAccent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        statusLabel,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: palette.bodyText,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            FilledButton.tonalIcon(
              onPressed: onConnectionAction,
              style: FilledButton.styleFrom(
                backgroundColor: palette.pillBackground,
                foregroundColor: palette.bodyText,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(7),
                  side: BorderSide(color: palette.border),
                ),
              ),
              icon: Icon(
                connectionStatus.isActive
                    ? Icons.bluetooth_disabled_rounded
                    : Icons.bluetooth_searching_rounded,
                size: 16,
              ),
              label: Text(
                connectionStatus.isActive ? 'Disconnect' : 'Connect',
              ),
            ),
          ],
        ),
        if (!isSimulationMode && statusDetail != null) ...[
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              statusDetail!,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: palette.mutedText,
                  ),
            ),
          ),
        ],
      ],
    );
  }

  IconData _iconForStatus(BleConnectionStatus status) {
    switch (status) {
      case BleConnectionStatus.connected:
        return Icons.bluetooth_connected_rounded;
      case BleConnectionStatus.scanning:
      case BleConnectionStatus.connecting:
      case BleConnectionStatus.reconnecting:
        return Icons.bluetooth_searching_rounded;
      case BleConnectionStatus.bluetoothOff:
      case BleConnectionStatus.permissionRequired:
      case BleConnectionStatus.disconnected:
        return Icons.bluetooth_rounded;
    }
  }
}

class _BatteryPill extends StatelessWidget {
  const _BatteryPill({
    required this.palette,
    required this.battery,
  });

  final AdaptivePalette palette;
  final int? battery;

  @override
  Widget build(BuildContext context) {
    final text = battery != null ? '$battery%' : '-- %';
    return FrostedSurface(
      palette: palette,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.battery_std_rounded, size: 16, color: palette.textAccent),
          const SizedBox(width: 4),
          Text(
            text,
            style: AdaptiveTypography.biometricNumber(
              Theme.of(context).textTheme.labelMedium,
              color: palette.bodyText,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _PolarityButton extends StatelessWidget {
  const _PolarityButton({
    required this.palette,
    required this.polarity,
    required this.onPressed,
  });

  final AdaptivePalette palette;
  final ThemePolarity polarity;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final isDark = polarity == ThemePolarity.dark;
    return Tooltip(
      message: 'Theme Polarity: ${polarity.shortLabel}',
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(7),
        child: FrostedSurface(
          palette: palette,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isDark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                size: 16,
                color: palette.textAccent,
              ),
              const SizedBox(width: 4),
              Text(
                isDark ? 'Night' : 'Day',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: palette.bodyText,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AudioButton extends StatelessWidget {
  const _AudioButton({
    required this.palette,
    required this.isMuted,
    required this.isCrossfading,
    required this.onPressed,
  });

  final AdaptivePalette palette;
  final bool isMuted;
  final bool isCrossfading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: isMuted ? 'Unmute Adaptive Audio' : 'Mute Adaptive Audio',
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(7),
        child: FrostedSurface(
          palette: palette,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isMuted
                    ? Icons.volume_off_rounded
                    : (isCrossfading
                        ? Icons.graphic_eq_rounded
                        : Icons.volume_up_rounded),
                size: 16,
                color: palette.textAccent,
              ),
              if (isCrossfading && !isMuted) ...[
                const SizedBox(width: 4),
                Text(
                  'Fade',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: palette.bodyText,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
