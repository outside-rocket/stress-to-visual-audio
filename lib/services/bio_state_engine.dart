import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/biometric_snapshot.dart';
import 'local_storage_service.dart';

/// Biometric Fusion & Anti-Flicker Engine.
///
/// Pipeline:
/// 1. 15-minute SpO2 TTL freshness gate
/// 2. Composite stress score (`WatchStress` + normalized HR + hypoxia penalty)
/// 3. Exponential Moving Average (`alpha = 0.25`)
/// 4. Hysteresis bands (`42/36`, `68/62`)
/// 5. 10-second continuous dwell timer prior to triggering an audio crossfade
class BioStateEngine extends ChangeNotifier {
  BioStateEngine({
    DateTime Function()? clock,
    bool enableTicker = true,
    this.onActiveStateChanged,
    Duration tickInterval = const Duration(seconds: 1),
    LocalStorageService? storage,
    this.historySampleInterval = const Duration(seconds: 60),
  })  : _clock = clock ?? DateTime.now,
        _storage = storage {
    _evaluation = _buildEvaluation(
      readings: _activeReadings,
      now: _clock(),
      applyEma: false,
    );
    if (enableTicker) {
      _ticker = Timer.periodic(tickInterval, (_) => evaluateStep());
    }
  }

  static const double emaAlpha = 0.25;
  static const Duration spo2Ttl = Duration(minutes: 15);
  static const Duration dwellDuration = Duration(seconds: 10);

  // Hysteresis thresholds
  static const double calmToModerateThreshold = 42.0;
  static const double moderateToCalmThreshold = 36.0;
  static const double moderateToStressedThreshold = 68.0;
  static const double stressedToModerateThreshold = 62.0;

  final DateTime Function() _clock;
  final void Function(AdaptiveStressState state)? onActiveStateChanged;
  final LocalStorageService? _storage;
  final Duration historySampleInterval;

  Timer? _ticker;
  bool _disposed = false;

  BiometricReadings _liveReadings = const BiometricReadings();
  ThemePolarity _polarity = ThemePolarity.light;
  HistoryRange _selectedRange = HistoryRange.day;
  List<BiometricHistorySample> _history = <BiometricHistorySample>[];
  DateTime? _lastHistoryRecordAt;
  bool _isSimulationMode = false;
  int _simHeartRate = 68;
  int _simWatchStress = 24;
  int _simSpo2 = 98;
  bool _simStaleSpo2 = false;
  DateTime? _simSpo2Timestamp;

  double _smoothedScore = 0.0;
  AdaptiveStressState _activeState = AdaptiveStressState.calm;
  AdaptiveStressState? _pendingCandidate;
  DateTime? _candidateSince;
  late BioAdaptiveEvaluation _evaluation;

  BioAdaptiveEvaluation get evaluation => _evaluation;
  ThemePolarity get polarity => _polarity;
  HistoryRange get selectedRange => _selectedRange;
  List<BiometricHistorySample> get allHistory =>
      List<BiometricHistorySample>.unmodifiable(_history);
  bool get isSimulationMode => _isSimulationMode;
  int get simHeartRate => _simHeartRate;
  int get simWatchStress => _simWatchStress;
  int get simSpo2 => _simSpo2;
  bool get simStaleSpo2 => _simStaleSpo2;

  /// Loads persisted polarity, selected range, and 30-day history.
  Future<PersistedAppState> hydrateFromStorage() async {
    final storage = _storage;
    if (storage == null) return const PersistedAppState();
    final state = await storage.load(now: _clock());
    if (_disposed) return state;
    _polarity = state.polarity;
    _selectedRange = state.selectedRange;
    _history = List<BiometricHistorySample>.from(state.history);
    if (_history.isNotEmpty) {
      _lastHistoryRecordAt = _history.last.timestamp;
    }
    notifyListeners();
    return state;
  }

  /// Sets the ambient luminance polarity (`Light (Day)` / `Dark (Night)`).
  void setPolarity(ThemePolarity next) {
    if (_polarity == next || _disposed) return;
    _polarity = next;
    unawaited(_storage?.savePolarity(next));
    notifyListeners();
  }

  /// Toggles between `Light (Day)` and `Dark (Night)` polarity.
  void togglePolarity() {
    setPolarity(
      _polarity == ThemePolarity.light
          ? ThemePolarity.dark
          : ThemePolarity.light,
    );
  }

  /// Selects the active Day / Week / Month chart range and persists it.
  void setSelectedRange(HistoryRange range) {
    if (_selectedRange == range || _disposed) return;
    _selectedRange = range;
    unawaited(_storage?.saveSelectedRange(range));
    notifyListeners();
  }

  /// Returns chronological samples within [range] relative to current clock.
  List<BiometricHistorySample> historyForRange(HistoryRange range) {
    final cutoff = _clock().subtract(range.span);
    return _history
        .where((sample) => !sample.timestamp.isBefore(cutoff))
        .toList(growable: false);
  }

  /// Computes aggregated statistics for [range].
  HistoryStatistics statsForRange(HistoryRange range) {
    return HistoryStatistics.fromSamples(range, historyForRange(range));
  }

  /// Seeds 30-day sample data into local storage for evaluator inspection.
  Future<void> seedDemoHistory() async {
    final storage = _storage;
    final generated = (storage ?? LocalStorageService()).generateDemoHistory(
      now: _clock(),
    );
    _history = generated;
    if (_history.isNotEmpty) {
      _lastHistoryRecordAt = _history.last.timestamp;
    }
    await storage?.saveHistory(_history);
    if (!_disposed) notifyListeners();
  }

  /// Clears stored biometric history from memory and local storage.
  Future<void> clearHistory() async {
    _history = <BiometricHistorySample>[];
    _lastHistoryRecordAt = null;
    await _storage?.clearHistory();
    if (!_disposed) notifyListeners();
  }

  BiometricReadings get _activeReadings {
    if (!_isSimulationMode) {
      return _liveReadings;
    }
    final now = _clock();
    final spo2Ts = _simStaleSpo2
        ? now.subtract(const Duration(minutes: 16))
        : (_simSpo2Timestamp ?? now);
    return BiometricReadings(
      heartRate: _simHeartRate,
      watchStress: _simWatchStress,
      spo2: _simSpo2,
      lastSpo2Timestamp: spo2Ts,
      battery: _liveReadings.battery ?? 92,
      updatedAt: now,
    );
  }

  /// Updates live telemetry from [WatchBleService].
  void updateLiveReadings(BiometricReadings readings, {bool stepNow = true}) {
    _liveReadings = readings;
    if (!_isSimulationMode && stepNow) {
      evaluateStep();
    } else if (_isSimulationMode) {
      notifyListeners();
    }
  }

  /// Enables or disables Evaluator Simulation Mode.
  void setSimulationMode(bool enabled) {
    if (_isSimulationMode == enabled) return;
    _isSimulationMode = enabled;
    if (enabled && !_simStaleSpo2) {
      _simSpo2Timestamp ??= _clock();
    }
    evaluateStep();
  }

  /// Updates Evaluator Simulation sliders / stale toggle.
  void updateSimulation({
    int? heartRate,
    int? watchStress,
    int? spo2,
    bool? simulateStaleSpo2,
  }) {
    if (heartRate != null) _simHeartRate = heartRate.clamp(40, 180);
    if (watchStress != null) _simWatchStress = watchStress.clamp(0, 100);
    if (spo2 != null) {
      _simSpo2 = spo2.clamp(70, 100);
      _simSpo2Timestamp = _clock();
    }
    if (simulateStaleSpo2 != null) {
      _simStaleSpo2 = simulateStaleSpo2;
      if (!simulateStaleSpo2) {
        _simSpo2Timestamp = _clock();
      }
    }
    if (_isSimulationMode) {
      evaluateStep();
    } else {
      notifyListeners();
    }
  }

  /// Applies a preset in Evaluator Simulation Mode.
  void applySimulationPreset({
    required int heartRate,
    required int watchStress,
    int spo2 = 98,
    bool staleSpo2 = false,
  }) {
    _isSimulationMode = true;
    _simHeartRate = heartRate;
    _simWatchStress = watchStress;
    _simSpo2 = spo2;
    _simStaleSpo2 = staleSpo2;
    _simSpo2Timestamp = staleSpo2 ? null : _clock();
    evaluateStep();
  }

  /// Advances one fusion/EMA/hysteresis/dwell cycle.
  ///
  /// Accepts an optional [now] timestamp for deterministic unit testing.
  void evaluateStep({DateTime? now}) {
    if (_disposed) return;
    final currentTime = now ?? _clock();
    final previousActive = _activeState;
    _evaluation = _buildEvaluation(
      readings: _activeReadings,
      now: currentTime,
      applyEma: true,
    );
    final stateChanged = _activeState != previousActive;
    if (stateChanged) {
      onActiveStateChanged?.call(_activeState);
    }
    _maybeRecordHistory(currentTime, force: stateChanged);
    notifyListeners();
  }

  void _maybeRecordHistory(DateTime now, {required bool force}) {
    final readings = _evaluation.readings;
    final hasTelemetry =
        readings.heartRate > 0 || readings.watchStress > 0 || _isSimulationMode;
    if (!hasTelemetry) return;

    final elapsedSinceLast = _lastHistoryRecordAt == null
        ? historySampleInterval
        : now.difference(_lastHistoryRecordAt!);

    if (!force && elapsedSinceLast < historySampleInterval) {
      return;
    }

    final sample = BiometricHistorySample(
      timestamp: now,
      smoothedScore: _evaluation.smoothedScore,
      rawScore: _evaluation.rawScore,
      heartRate: readings.heartRate,
      watchStress: readings.watchStress,
      spo2: readings.spo2,
      isSpo2Fresh: _evaluation.isSpo2Fresh,
      state: _evaluation.activeState,
    );

    final cutoff = now.subtract(LocalStorageService.retentionWindow);
    _history = <BiometricHistorySample>[
      ..._history.where((s) => !s.timestamp.isBefore(cutoff)),
      sample,
    ];
    if (_history.length > LocalStorageService.maxHistorySamples) {
      _history = _history.sublist(
        _history.length - LocalStorageService.maxHistorySamples,
      );
    }
    _lastHistoryRecordAt = now;
    unawaited(_storage?.saveHistory(_history));
  }

  BioAdaptiveEvaluation _buildEvaluation({
    required BiometricReadings readings,
    required DateTime now,
    required bool applyEma,
  }) {
    // 1. SpO2 Freshness Gate (15-Minute TTL)
    Duration? spo2Remaining;
    var isSpo2Fresh = false;
    if (readings.spo2 > 0 && readings.lastSpo2Timestamp != null) {
      final elapsed = now.difference(readings.lastSpo2Timestamp!);
      if (!elapsed.isNegative && elapsed.inMinutes < spo2Ttl.inMinutes) {
        isSpo2Fresh = true;
        spo2Remaining = spo2Ttl - elapsed;
      }
    }

    // 2. Composite Stress Score
    final hrNorm = ((readings.heartRate - 60) / 55.0 * 100.0).clamp(0.0, 100.0);
    final spo2Penalty =
        (isSpo2Fresh && readings.spo2 < 96) ? (96 - readings.spo2) * 8.0 : 0.0;
    final usedHrFallback = readings.watchStress <= 0;

    final double rawScore;
    if (!usedHrFallback) {
      rawScore =
          (0.60 * readings.watchStress + 0.40 * hrNorm + spo2Penalty).clamp(
        0.0,
        100.0,
      );
    } else {
      rawScore = (hrNorm + spo2Penalty).clamp(0.0, 100.0);
    }

    // 3. EMA Filter
    if (applyEma) {
      _smoothedScore =
          (emaAlpha * rawScore + (1.0 - emaAlpha) * _smoothedScore)
              .clamp(0.0, 100.0);
    }

    // 4. Hysteresis Bands
    final candidateState =
        _applyHysteresis(_activeState, _smoothedScore);

    // 5. 10-Second Dwell Timer
    var dwellElapsed = Duration.zero;
    if (candidateState == _activeState) {
      _pendingCandidate = null;
      _candidateSince = null;
    } else {
      if (_pendingCandidate != candidateState) {
        _pendingCandidate = candidateState;
        _candidateSince = now;
      }
      dwellElapsed = now.difference(_candidateSince!);
      if (dwellElapsed >= dwellDuration) {
        _activeState = candidateState;
        _pendingCandidate = null;
        _candidateSince = null;
        dwellElapsed = Duration.zero;
      }
    }

    return BioAdaptiveEvaluation(
      readings: readings,
      hrNorm: hrNorm,
      spo2Penalty: spo2Penalty,
      isSpo2Fresh: isSpo2Fresh,
      spo2RemainingTtl: spo2Remaining,
      rawScore: rawScore,
      smoothedScore: _smoothedScore,
      activeState: _activeState,
      candidateState: candidateState,
      pendingCandidate: _pendingCandidate,
      dwellElapsed: dwellElapsed,
      dwellDuration: dwellDuration,
      usedHrFallback: usedHrFallback,
      isSimulationMode: _isSimulationMode,
    );
  }

  AdaptiveStressState _applyHysteresis(
    AdaptiveStressState current,
    double score,
  ) {
    switch (current) {
      case AdaptiveStressState.calm:
        if (score >= moderateToStressedThreshold) {
          return AdaptiveStressState.stressed;
        }
        if (score >= calmToModerateThreshold) {
          return AdaptiveStressState.moderate;
        }
        return AdaptiveStressState.calm;

      case AdaptiveStressState.moderate:
        if (score >= moderateToStressedThreshold) {
          return AdaptiveStressState.stressed;
        }
        if (score <= moderateToCalmThreshold) {
          return AdaptiveStressState.calm;
        }
        return AdaptiveStressState.moderate;

      case AdaptiveStressState.stressed:
        if (score <= moderateToCalmThreshold) {
          return AdaptiveStressState.calm;
        }
        if (score <= stressedToModerateThreshold) {
          return AdaptiveStressState.moderate;
        }
        return AdaptiveStressState.stressed;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker?.cancel();
    _ticker = null;
    super.dispose();
  }
}
