import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mestra/main.dart';
import 'package:mestra/models/biometric_snapshot.dart';
import 'package:mestra/services/audio_crossfader.dart';
import 'package:mestra/services/bio_state_engine.dart';
import 'package:mestra/services/local_storage_service.dart';
import 'package:mestra/services/watch_ble_service.dart';
import 'package:mestra/theme/adaptive_typography.dart';
import 'package:mestra/ui/info_screen.dart';
import 'package:mestra/ui/simulator_screen.dart';
import 'package:mestra/ui/widgets/adaptive_state_card.dart';

void main() {
  testWidgets(
      'Dashboard displays chart, typography, Info (!) and Developer (flask) navigation',
      (tester) async {
    final storage = LocalStorageService(store: InMemoryKeyValueStore());
    final ble = WatchBleService();
    final crossfader = AudioCrossfader(
      assetExistsChecker: (_) async => false,
    );
    final engine = BioStateEngine(
      enableTicker: false,
      storage: storage,
    );

    await tester.pumpWidget(
      BioAdaptiveApp(
        bleService: ble,
        engine: engine,
        crossfader: crossfader,
        storage: storage,
        autoStartServices: false,
      ),
    );

    expect(find.text('MeSTra'), findsOneWidget);
    final titleText = tester.widget<Text>(find.text('MeSTra'));
    expect(titleText.style?.fontFamily, AdaptiveTypography.headingFamily);

    final bpmText = tester.widget<Text>(find.text('-- BPM'));
    expect(bpmText.style?.fontFamily, AdaptiveTypography.biometricFamily);
    expect(
      bpmText.style?.fontFeatures,
      contains(const FontFeature.tabularFigures()),
    );

    final subtitleText = tester.widget<Text>(
      find.text('Bio-Adaptive Stress & Auditory Regulation'),
    );
    expect(subtitleText.style?.fontFamily, AdaptiveTypography.bodyFamily);

    expect(
      find.descendant(
        of: find.byType(AdaptiveStateCard),
        matching: find.text('Calm'),
      ),
      findsOneWidget,
    );
    expect(find.text('-- % (Expired)'), findsOneWidget);
    expect(find.text('Stress & Load History'), findsOneWidget);
    expect(find.text('Day'), findsWidgets);
    expect(find.text('Week'), findsOneWidget);
    expect(find.text('Month'), findsOneWidget);

    // Verify bottom-left Info (!) and Developer (conical flask) icons exist,
    // and bottom-right Play/Pause button replaces the old polarity/live badge.
    final infoBtn = find.byKey(const Key('nav_info_button'));
    final devBtn = find.byKey(const Key('nav_developer_button'));
    final playPauseBtn = find.byKey(const Key('audio_play_pause_button'));
    expect(infoBtn, findsOneWidget);
    expect(devBtn, findsOneWidget);
    expect(playPauseBtn, findsOneWidget);
    expect(find.text('Light (Day) · Live'), findsNothing);
    expect(
      tester.getTopLeft(infoBtn).dx,
      lessThan(tester.getTopLeft(devBtn).dx),
    );
    expect(
      tester.getTopLeft(devBtn).dx,
      lessThan(tester.getTopLeft(playPauseBtn).dx),
    );

    // Verify Play/Pause button toggles AudioCrossfader user pause state.
    expect(find.text('Play'), findsOneWidget);
    await tester.tap(playPauseBtn);
    await tester.pumpAndSettle();
    expect(crossfader.isUserPaused, isFalse);

    // 1. Open Info (!) page and verify stats & scientific citations.
    await tester.tap(infoBtn);
    await tester.pumpAndSettle();
    expect(find.byType(InfoScreen), findsOneWidget);
    expect(find.text('Stats & Scientific Basis'), findsOneWidget);
    expect(find.text('Stored Biometric Statistics'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    // 2. Open Developer (flask) page, toggle Dark Polarity, Simulation, and 30d demo.
    await tester.tap(devBtn);
    await tester.pumpAndSettle();
    expect(find.byType(SimulatorScreen), findsOneWidget);
    expect(find.text('Developer & Simulator'), findsOneWidget);
    expect(find.text('Theme Polarity (Ambient Lighting)'), findsOneWidget);

    await tester.tap(find.text('Dark (Night)'));
    await tester.pumpAndSettle();
    expect(engine.polarity, ThemePolarity.dark);

    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(engine.isSimulationMode, isTrue);

    await tester.scrollUntilVisible(
      find.text('Load 30d Demo'),
      200.0,
    );
    await tester.tap(find.text('Load 30d Demo'));
    await tester.pumpAndSettle();
    expect(engine.allHistory.length, greaterThan(50));

    // Return to dashboard and verify Week/Month views work on the main page.
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Month'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Month'));
    await tester.pumpAndSettle();
    expect(engine.selectedRange, HistoryRange.month);

    ble.dispose();
    engine.dispose();
    crossfader.dispose();
  });
}
