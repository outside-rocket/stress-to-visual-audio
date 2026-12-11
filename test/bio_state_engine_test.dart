import 'package:flutter_test/flutter_test.dart';
import 'package:mestra/models/biometric_snapshot.dart';
import 'package:mestra/services/bio_state_engine.dart';

void main() {
  group('BioStateEngine', () {
    test('enforces 15-minute SpO2 TTL freshness gate and hypoxia penalty', () {
      var now = DateTime(2026, 12, 11, 12, 0, 0);
      final engine = BioStateEngine(clock: () => now, enableTicker: false);

      // SpO2 = 93 -> hypoxia penalty = (96 - 93) * 8 = 24
      // HR = 60 -> hrNorm = 0, watchStress = 50 -> 0.6*50 + 0 + 24 = 54.0
      engine.updateLiveReadings(
        BiometricReadings(
          heartRate: 60,
          watchStress: 50,
          spo2: 93,
          lastSpo2Timestamp: now,
        ),
        stepNow: false,
      );

      now = now.add(const Duration(minutes: 14, seconds: 59));
      engine.evaluateStep(now: now);
      expect(engine.evaluation.isSpo2Fresh, isTrue);
      expect(engine.evaluation.spo2Penalty, closeTo(24.0, 0.001));
      expect(engine.evaluation.rawScore, closeTo(54.0, 0.001));
      expect(engine.evaluation.spo2DisplayText, '93%');

      // At exactly 15 minutes elapsed, SpO2 is expired and excluded.
      now = now.add(const Duration(seconds: 1));
      engine.evaluateStep(now: now);
      expect(engine.evaluation.isSpo2Fresh, isFalse);
      expect(engine.evaluation.spo2Penalty, 0.0);
      expect(engine.evaluation.rawScore, closeTo(30.0, 0.001));
      expect(engine.evaluation.spo2DisplayText, '-- % (Expired)');
    });

    test('uses HR-only fallback when watchStress is 0', () {
      final now = DateTime(2026, 12, 11, 12, 0, 0);
      final engine = BioStateEngine(clock: () => now, enableTicker: false);

      // HR = 115 -> (115 - 60) / 55 * 100 = 100.0
      engine.updateLiveReadings(
        BiometricReadings(
          heartRate: 115,
          watchStress: 0,
          spo2: 98,
          lastSpo2Timestamp: now,
        ),
        stepNow: false,
      );
      engine.evaluateStep(now: now);

      expect(engine.evaluation.usedHrFallback, isTrue);
      expect(engine.evaluation.hrNorm, closeTo(100.0, 0.001));
      expect(engine.evaluation.rawScore, closeTo(100.0, 0.001));
      expect(engine.evaluation.smoothedScore, closeTo(25.0, 0.001));
    });

    test('applies EMA smoothing, hysteresis bands, and 10s dwell timer', () {
      var now = DateTime(2026, 12, 11, 12, 0, 0);
      final transitions = <AdaptiveStressState>[];
      final engine = BioStateEngine(
        clock: () => now,
        enableTicker: false,
        onActiveStateChanged: transitions.add,
      );

      // Drive rawScore = 60 -> EMA gradually climbs above 42.
      engine.updateLiveReadings(
        BiometricReadings(
          heartRate: 93, // (33/55)*100 = 60
          watchStress: 60,
          spo2: 98,
          lastSpo2Timestamp: now,
        ),
        stepNow: false,
      );

      // Run EMA steps until smoothedScore >= 42.
      for (var i = 0; i < 6; i++) {
        now = now.add(const Duration(seconds: 1));
        engine.evaluateStep(now: now);
      }
      expect(engine.evaluation.smoothedScore, greaterThanOrEqualTo(42.0));
      expect(engine.evaluation.candidateState, AdaptiveStressState.moderate);
      // Dwell has not reached 10s yet, so activeState remains calm.
      expect(engine.evaluation.activeState, AdaptiveStressState.calm);
      expect(transitions, isEmpty);

      // Hold continuously for 10 seconds from candidate onset.
      for (var i = 0; i < 10; i++) {
        now = now.add(const Duration(seconds: 1));
        engine.evaluateStep(now: now);
      }
      expect(engine.evaluation.activeState, AdaptiveStressState.moderate);
      expect(transitions, [AdaptiveStressState.moderate]);

      // Drop score to 38 (between 36 and 42 hysteresis band): stays moderate!
      engine.updateLiveReadings(
        const BiometricReadings(heartRate: 60, watchStress: 63),
        stepNow: false,
      );
      // Adjust readings to steady rawScore = 38 -> watchStress=63*0.6 = 37.8 (close to 38)
      // Wait for EMA to settle around 38.
      for (var i = 0; i < 20; i++) {
        now = now.add(const Duration(seconds: 1));
        engine.evaluateStep(now: now);
      }
      expect(engine.evaluation.smoothedScore, closeTo(37.8, 0.5));
      expect(engine.evaluation.candidateState, AdaptiveStressState.moderate);
      expect(engine.evaluation.activeState, AdaptiveStressState.moderate);
    });

    test('resets dwell timer if candidate flickers back before 10 seconds', () {
      var now = DateTime(2026, 12, 11, 12, 0, 0);
      final engine = BioStateEngine(clock: () => now, enableTicker: false);

      // Drive smoothed score high -> candidate becomes stressed (>= 68).
      engine.updateLiveReadings(
        const BiometricReadings(heartRate: 115, watchStress: 100),
        stepNow: false,
      );
      for (var i = 0; i < 8; i++) {
        now = now.add(const Duration(seconds: 1));
        engine.evaluateStep(now: now);
      }
      expect(engine.evaluation.pendingCandidate, isNotNull);

      // Drop back to 0 briefly -> EMA drops below 36 -> dwell timer resets.
      engine.updateLiveReadings(
        const BiometricReadings(heartRate: 55, watchStress: 0),
        stepNow: false,
      );
      for (var i = 0; i < 6; i++) {
        now = now.add(const Duration(seconds: 1));
        engine.evaluateStep(now: now);
      }
      expect(engine.evaluation.activeState, AdaptiveStressState.calm);
      expect(engine.evaluation.pendingCandidate, isNull);
    });
  });
}
