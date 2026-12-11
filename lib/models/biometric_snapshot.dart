import 'package:flutter/foundation.dart';

/// Ambient luminance polarity adapting visual contrast to room lighting.
///
/// Supports dual adaptation: chromatic adaptation to internal stress biomarkers
/// and luminance polarity adaptation to external ambient lighting
/// (Piepenbrock et al., 2014; Xie et al., 2021).
enum ThemePolarity {
  light,
  dark,
}

extension ThemePolarityMeta on ThemePolarity {
  String get shortLabel {
    switch (this) {
      case ThemePolarity.light:
        return 'Light (Day)';
      case ThemePolarity.dark:
        return 'Dark (Night)';
    }
  }

  String get environmentLabel {
    switch (this) {
      case ThemePolarity.light:
        return 'Day / Bright Room';
      case ThemePolarity.dark:
        return 'Night / Dim Room';
    }
  }

  String get rationale {
    switch (this) {
      case ThemePolarity.light:
        return 'Positive polarity optimizes daytime visual acuity and reading speed (Piepenbrock et al., 2014).';
      case ThemePolarity.dark:
        return 'Negative polarity lowers screen glare and nocturnal visual fatigue in dim environments (Xie et al., 2021).';
    }
  }
}

/// Evidence-based physiological stress states mapped to UI palettes and audio tracks.
enum AdaptiveStressState {
  calm,
  moderate,
  stressed,
}

extension AdaptiveStressStateMeta on AdaptiveStressState {
  String get label {
    switch (this) {
      case AdaptiveStressState.calm:
        return 'Calm';
      case AdaptiveStressState.moderate:
        return 'Moderate Load';
      case AdaptiveStressState.stressed:
        return 'High Stress';
    }
  }

  String get scoreBand {
    switch (this) {
      case AdaptiveStressState.calm:
        return '0 – 38';
      case AdaptiveStressState.moderate:
        return '39 – 65';
      case AdaptiveStressState.stressed:
        return '66 – 100';
    }
  }

  String get audioTitle {
    switch (this) {
      case AdaptiveStressState.calm:
        return 'Ambient Acoustic / Nature (60–70 BPM)';
      case AdaptiveStressState.moderate:
        return 'Low-Tempo Instrumental (60 BPM, No Lyrics)';
      case AdaptiveStressState.stressed:
        return 'Low-Frequency Auditory Beat Stimulation (~60 BPM)';
    }
  }

  /// Asset path relative to `assets/` for `audioplayers` [AssetSource].
  String get audioplayersAssetPath {
    switch (this) {
      case AdaptiveStressState.calm:
        return 'audio/calm.mp3';
      case AdaptiveStressState.moderate:
        return 'audio/moderate_blue.mp3';
      case AdaptiveStressState.stressed:
        return 'audio/stressed_abs.mp3';
    }
  }

  /// Full bundle key for `rootBundle.load`.
  String get bundleAssetPath => 'assets/$audioplayersAssetPath';

  String get clinicalBasis {
    switch (this) {
      case AdaptiveStressState.calm:
        return 'Cool greens maintain parasympathetic equilibrium and minimize visual fatigue.';
      case AdaptiveStressState.moderate:
        return 'Short-wavelength blue hues lower heart rate and autonomic arousal.';
      case AdaptiveStressState.stressed:
        return 'Auditory Beat Stimulation (ABS) reduces somatic and cognitive state anxiety; zero red/orange prevents sympathetic arousal.';
    }
  }

  String get citation {
    switch (this) {
      case AdaptiveStressState.calm:
        return 'Al-Ayash et al., 2016';
      case AdaptiveStressState.moderate:
        return 'Abbas et al., 2006; Al-Ayash et al., 2016';
      case AdaptiveStressState.stressed:
        return 'Mullen et al., 2026 (PLOS Mental Health); Gerard, 1958';
    }
  }
}

/// Lifecycle states for the Fastrack `FT_38091` BLE connection.
enum BleConnectionStatus {
  disconnected,
  permissionRequired,
  bluetoothOff,
  scanning,
  connecting,
  connected,
  reconnecting,
}

extension BleConnectionStatusLabel on BleConnectionStatus {
  String get label {
    switch (this) {
      case BleConnectionStatus.disconnected:
        return 'Disconnected';
      case BleConnectionStatus.permissionRequired:
        return 'Permissions Needed';
      case BleConnectionStatus.bluetoothOff:
        return 'Bluetooth Off';
      case BleConnectionStatus.scanning:
        return 'Scanning FT_38091...';
      case BleConnectionStatus.connecting:
        return 'Connecting...';
      case BleConnectionStatus.connected:
        return 'Connected · FT_38091';
      case BleConnectionStatus.reconnecting:
        return 'Reconnecting...';
    }
  }

  bool get isActive =>
      this == BleConnectionStatus.scanning ||
      this == BleConnectionStatus.connecting ||
      this == BleConnectionStatus.connected ||
      this == BleConnectionStatus.reconnecting;
}

/// Raw physiological telemetry from the watch or evaluator simulation.
@immutable
class BiometricReadings {
  const BiometricReadings({
    this.heartRate = 0,
    this.watchStress = 0,
    this.spo2 = 0,
    this.lastSpo2Timestamp,
    this.battery,
    this.updatedAt,
  });

  final int heartRate;
  final int watchStress;
  final int spo2;
  final DateTime? lastSpo2Timestamp;
  final int? battery;
  final DateTime? updatedAt;

  BiometricReadings copyWith({
    int? heartRate,
    int? watchStress,
    int? spo2,
    DateTime? lastSpo2Timestamp,
    bool clearSpo2Timestamp = false,
    int? battery,
    DateTime? updatedAt,
  }) {
    return BiometricReadings(
      heartRate: heartRate ?? this.heartRate,
      watchStress: watchStress ?? this.watchStress,
      spo2: spo2 ?? this.spo2,
      lastSpo2Timestamp: clearSpo2Timestamp
          ? null
          : (lastSpo2Timestamp ?? this.lastSpo2Timestamp),
      battery: battery ?? this.battery,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// Processed output of the Biometric Fusion & Anti-Flicker Pipeline.
@immutable
class BioAdaptiveEvaluation {
  const BioAdaptiveEvaluation({
    required this.readings,
    required this.hrNorm,
    required this.spo2Penalty,
    required this.isSpo2Fresh,
    required this.spo2RemainingTtl,
    required this.rawScore,
    required this.smoothedScore,
    required this.activeState,
    required this.candidateState,
    required this.pendingCandidate,
    required this.dwellElapsed,
    required this.dwellDuration,
    required this.usedHrFallback,
    required this.isSimulationMode,
  });

  final BiometricReadings readings;
  final double hrNorm;
  final double spo2Penalty;
  final bool isSpo2Fresh;
  final Duration? spo2RemainingTtl;
  final double rawScore;
  final double smoothedScore;
  final AdaptiveStressState activeState;
  final AdaptiveStressState candidateState;
  final AdaptiveStressState? pendingCandidate;
  final Duration dwellElapsed;
  final Duration dwellDuration;
  final bool usedHrFallback;
  final bool isSimulationMode;

  double get dwellProgress {
    if (pendingCandidate == null || dwellDuration.inMilliseconds <= 0) {
      return 0.0;
    }
    return (dwellElapsed.inMilliseconds / dwellDuration.inMilliseconds)
        .clamp(0.0, 1.0);
  }

  int get dwellRemainingSeconds {
    if (pendingCandidate == null) {
      return 0;
    }
    final remainingMs =
        (dwellDuration.inMilliseconds - dwellElapsed.inMilliseconds)
            .clamp(0, dwellDuration.inMilliseconds);
    return (remainingMs / 1000).ceil();
  }

  String get spo2DisplayText =>
      isSpo2Fresh ? '${readings.spo2}%' : '-- % (Expired)';
}

/// Time windows supported by the historical stress & load chart.
enum HistoryRange {
  day,
  week,
  month,
}

extension HistoryRangeMeta on HistoryRange {
  String get label {
    switch (this) {
      case HistoryRange.day:
        return 'Day';
      case HistoryRange.week:
        return 'Week';
      case HistoryRange.month:
        return 'Month';
    }
  }

  String get subtitle {
    switch (this) {
      case HistoryRange.day:
        return 'Last 24 hours';
      case HistoryRange.week:
        return 'Last 7 days';
      case HistoryRange.month:
        return 'Last 30 days';
    }
  }

  Duration get span {
    switch (this) {
      case HistoryRange.day:
        return const Duration(hours: 24);
      case HistoryRange.week:
        return const Duration(days: 7);
      case HistoryRange.month:
        return const Duration(days: 30);
    }
  }
}

/// Persisted physiological sample for Day / Week / Month analytics.
@immutable
class BiometricHistorySample {
  const BiometricHistorySample({
    required this.timestamp,
    required this.smoothedScore,
    required this.rawScore,
    required this.heartRate,
    required this.watchStress,
    required this.spo2,
    required this.isSpo2Fresh,
    required this.state,
  });

  final DateTime timestamp;
  final double smoothedScore;
  final double rawScore;
  final int heartRate;
  final int watchStress;
  final int spo2;
  final bool isSpo2Fresh;
  final AdaptiveStressState state;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'ts': timestamp.millisecondsSinceEpoch,
        'smooth': double.parse(smoothedScore.toStringAsFixed(2)),
        'raw': double.parse(rawScore.toStringAsFixed(2)),
        'hr': heartRate,
        'stress': watchStress,
        'spo2': spo2,
        'spo2Fresh': isSpo2Fresh,
        'state': state.name,
      };

  factory BiometricHistorySample.fromJson(Map<String, dynamic> json) {
    final stateName = json['state'] as String? ?? 'calm';
    final state = AdaptiveStressState.values.firstWhere(
      (s) => s.name == stateName,
      orElse: () => AdaptiveStressState.calm,
    );
    return BiometricHistorySample(
      timestamp: DateTime.fromMillisecondsSinceEpoch(
        (json['ts'] as num?)?.toInt() ?? 0,
      ),
      smoothedScore: (json['smooth'] as num?)?.toDouble() ?? 0.0,
      rawScore: (json['raw'] as num?)?.toDouble() ?? 0.0,
      heartRate: (json['hr'] as num?)?.toInt() ?? 0,
      watchStress: (json['stress'] as num?)?.toInt() ?? 0,
      spo2: (json['spo2'] as num?)?.toInt() ?? 0,
      isSpo2Fresh: json['spo2Fresh'] as bool? ?? false,
      state: state,
    );
  }
}

/// Aggregated statistics for a [HistoryRange] window.
@immutable
class HistoryStatistics {
  const HistoryStatistics({
    required this.range,
    required this.sampleCount,
    required this.avgScore,
    required this.minScore,
    required this.maxScore,
    required this.avgHeartRate,
    required this.calmPercent,
    required this.moderatePercent,
    required this.stressedPercent,
    required this.freshSpo2Count,
  });

  final HistoryRange range;
  final int sampleCount;
  final double avgScore;
  final double minScore;
  final double maxScore;
  final double avgHeartRate;
  final double calmPercent;
  final double moderatePercent;
  final double stressedPercent;
  final int freshSpo2Count;

  factory HistoryStatistics.fromSamples(
    HistoryRange range,
    List<BiometricHistorySample> samples,
  ) {
    if (samples.isEmpty) {
      return HistoryStatistics(
        range: range,
        sampleCount: 0,
        avgScore: 0.0,
        minScore: 0.0,
        maxScore: 0.0,
        avgHeartRate: 0.0,
        calmPercent: 0.0,
        moderatePercent: 0.0,
        stressedPercent: 0.0,
        freshSpo2Count: 0,
      );
    }

    var scoreSum = 0.0;
    var minScore = samples.first.smoothedScore;
    var maxScore = samples.first.smoothedScore;
    var hrSum = 0;
    var hrCount = 0;
    var calmCount = 0;
    var moderateCount = 0;
    var stressedCount = 0;
    var freshSpo2Count = 0;

    for (final s in samples) {
      scoreSum += s.smoothedScore;
      if (s.smoothedScore < minScore) minScore = s.smoothedScore;
      if (s.smoothedScore > maxScore) maxScore = s.smoothedScore;
      if (s.heartRate > 0) {
        hrSum += s.heartRate;
        hrCount++;
      }
      if (s.isSpo2Fresh) freshSpo2Count++;
      switch (s.state) {
        case AdaptiveStressState.calm:
          calmCount++;
        case AdaptiveStressState.moderate:
          moderateCount++;
        case AdaptiveStressState.stressed:
          stressedCount++;
      }
    }

    final total = samples.length.toDouble();
    return HistoryStatistics(
      range: range,
      sampleCount: samples.length,
      avgScore: scoreSum / total,
      minScore: minScore,
      maxScore: maxScore,
      avgHeartRate: hrCount > 0 ? hrSum / hrCount : 0.0,
      calmPercent: (calmCount / total) * 100.0,
      moderatePercent: (moderateCount / total) * 100.0,
      stressedPercent: (stressedCount / total) * 100.0,
      freshSpo2Count: freshSpo2Count,
    );
  }
}
