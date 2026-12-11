import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'models/biometric_snapshot.dart';
import 'services/audio_crossfader.dart';
import 'services/bio_state_engine.dart';
import 'services/local_storage_service.dart';
import 'services/watch_ble_service.dart';
import 'theme/adaptive_typography.dart';
import 'ui/dashboard_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const BioAdaptiveApp());
}

/// Root Flutter application wiring BLE telemetry, biometric fusion,
/// continuous color interpolation, and dual-deck audio crossfading.
class BioAdaptiveApp extends StatefulWidget {
  const BioAdaptiveApp({
    super.key,
    this.bleService,
    this.engine,
    this.crossfader,
    this.storage,
    this.autoStartServices = true,
  });

  final WatchBleService? bleService;
  final BioStateEngine? engine;
  final AudioCrossfader? crossfader;
  final LocalStorageService? storage;
  final bool autoStartServices;

  @override
  State<BioAdaptiveApp> createState() => _BioAdaptiveAppState();
}

class _BioAdaptiveAppState extends State<BioAdaptiveApp> {
  late final LocalStorageService _storage;
  late final AudioCrossfader _crossfader;
  late final BioStateEngine _engine;
  late final WatchBleService _bleService;
  late final bool _ownsCrossfader;
  late final bool _ownsEngine;
  late final bool _ownsBleService;

  @override
  void initState() {
    super.initState();
    _ownsCrossfader = widget.crossfader == null;
    _ownsEngine = widget.engine == null;
    _ownsBleService = widget.bleService == null;

    _storage = widget.storage ?? LocalStorageService();
    _crossfader = widget.crossfader ?? AudioCrossfader();
    _engine = widget.engine ??
        BioStateEngine(
          storage: _storage,
          onActiveStateChanged: (AdaptiveStressState nextState) {
            unawaited(_crossfader.transitionTo(nextState));
          },
        );
    _bleService = widget.bleService ??
        WatchBleService(
          onReadingsUpdated: (readings) {
            _engine.updateLiveReadings(readings);
          },
        );

    if (widget.autoStartServices) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(_hydrateAndStart());
      });
    }
  }

  Future<void> _hydrateAndStart() async {
    final persisted = await _engine.hydrateFromStorage();
    if (!mounted) return;
    await _crossfader.setMuted(persisted.isMuted);
    if (!mounted) return;
    await _crossfader.start(_engine.evaluation.activeState);
    if (!mounted) return;
    await _bleService.requestPermissionsAndStart();
  }

  @override
  void dispose() {
    if (_ownsBleService) _bleService.dispose();
    if (_ownsEngine) _engine.dispose();
    if (_ownsCrossfader) _crossfader.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final baseTheme = ThemeData(
      useMaterial3: true,
      fontFamily: AdaptiveTypography.bodyFamily,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF1B4332),
        brightness: Brightness.light,
      ),
    );

    return MaterialApp(
      title: 'MeSTra · Bio-Adaptive Stress Interface',
      debugShowCheckedModeBanner: false,
      theme: baseTheme.copyWith(
        textTheme: AdaptiveTypography.buildTextTheme(baseTheme.textTheme),
      ),
      home: DashboardScreen(
        bleService: _bleService,
        engine: _engine,
        crossfader: _crossfader,
        storage: _storage,
      ),
    );
  }
}
