import 'package:flutter_test/flutter_test.dart';
import 'package:mestra/models/biometric_snapshot.dart';
import 'package:mestra/services/bio_state_engine.dart';
import 'package:mestra/services/local_storage_service.dart';

void main() {
  group('LocalStorageService & BioStateEngine Persistence', () {
    test('persists polarity, range, and biometric history across restarts',
        () async {
      final store = InMemoryKeyValueStore();
      var now = DateTime(2026, 12, 11, 12, 0, 0);

      final storage1 = LocalStorageService(store: store);
      final engine1 = BioStateEngine(
        clock: () => now,
        enableTicker: false,
        storage: storage1,
        historySampleInterval: const Duration(seconds: 60),
      );

      engine1.setPolarity(ThemePolarity.dark);
      engine1.setSelectedRange(HistoryRange.week);
      engine1.updateLiveReadings(
        BiometricReadings(
          heartRate: 88,
          watchStress: 55,
          spo2: 98,
          lastSpo2Timestamp: now,
        ),
        stepNow: false,
      );
      engine1.evaluateStep(now: now);
      now = now.add(const Duration(seconds: 65));
      engine1.evaluateStep(now: now);

      await Future<void>.delayed(Duration.zero);
      expect(engine1.allHistory.length, 2);

      // Simulate fresh app restart reading from the same KeyValueStore.
      final storage2 = LocalStorageService(store: store);
      final engine2 = BioStateEngine(
        clock: () => now,
        enableTicker: false,
        storage: storage2,
      );
      final hydrated = await engine2.hydrateFromStorage();

      expect(hydrated.polarity, ThemePolarity.dark);
      expect(engine2.polarity, ThemePolarity.dark);
      expect(engine2.selectedRange, HistoryRange.week);
      expect(engine2.allHistory.length, 2);
      expect(engine2.statsForRange(HistoryRange.day).sampleCount, 2);

      engine1.dispose();
      engine2.dispose();
    });

    test('seeds and clears 30-day demo history cleanly across Day/Week/Month',
        () async {
      final store = InMemoryKeyValueStore();
      final storage = LocalStorageService(store: store);
      final now = DateTime(2026, 12, 11, 12, 0, 0);
      final engine = BioStateEngine(
        clock: () => now,
        enableTicker: false,
        storage: storage,
      );

      await engine.seedDemoHistory();
      final dayCount = engine.historyForRange(HistoryRange.day).length;
      final weekCount = engine.historyForRange(HistoryRange.week).length;
      final monthCount = engine.historyForRange(HistoryRange.month).length;

      expect(dayCount, greaterThan(10));
      expect(weekCount, greaterThan(dayCount));
      expect(monthCount, greaterThan(weekCount));

      await engine.clearHistory();
      expect(engine.allHistory, isEmpty);

      engine.dispose();
    });
  });
}
