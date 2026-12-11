import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/biometric_snapshot.dart';

/// Minimal abstraction over [AudioPlayer] for testable dual-deck crossfading.
abstract class DeckAudioPlayer {
  Future<void> setReleaseMode(ReleaseMode mode);
  Future<void> setVolume(double volume);
  Future<void> playAsset(String assetPath);
  Future<void> pause();
  Future<void> stop();
  Future<void> dispose();
}

/// Production [DeckAudioPlayer] backed by `package:audioplayers`.
class AudioplayersDeckPlayer implements DeckAudioPlayer {
  AudioplayersDeckPlayer() : _player = AudioPlayer();

  final AudioPlayer _player;

  @override
  Future<void> setReleaseMode(ReleaseMode mode) => _player.setReleaseMode(mode);

  @override
  Future<void> setVolume(double volume) => _player.setVolume(volume);

  @override
  Future<void> playAsset(String assetPath) =>
      _player.play(AssetSource(assetPath));

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> dispose() => _player.dispose();
}

/// Dual-deck looping audio crossfader with zero playback gaps and graceful
/// silent fallback if audio assets or platform audio channels are unavailable.
class AudioCrossfader extends ChangeNotifier {
  AudioCrossfader({
    DeckAudioPlayer? deckA,
    DeckAudioPlayer? deckB,
    Future<bool> Function(String bundleAssetPath)? assetExistsChecker,
    this.crossfadeSteps = 30,
    this.stepInterval = const Duration(milliseconds: 100),
  })  : _deckA = deckA ?? AudioplayersDeckPlayer(),
        _deckB = deckB ?? AudioplayersDeckPlayer(),
        _assetExistsChecker = assetExistsChecker ?? _defaultAssetExistsChecker;

  final DeckAudioPlayer _deckA;
  final DeckAudioPlayer _deckB;
  final Future<bool> Function(String bundleAssetPath) _assetExistsChecker;

  /// 30 steps x 100ms = 3.0s total crossfade.
  final int crossfadeSteps;
  final Duration stepInterval;

  bool _initialized = false;
  bool _disposed = false;
  bool _isDeckAActive = true;
  bool _isMuted = false;
  bool _isUserPaused = false;
  bool _isPlaying = false;
  bool _isCrossfading = false;
  bool _isSilentFallback = false;
  String? _statusMessage;

  AdaptiveStressState _currentState = AdaptiveStressState.calm;
  double _deckAVolume = 0.0;
  double _deckBVolume = 0.0;
  Timer? _fadeTimer;

  AdaptiveStressState get currentState => _currentState;
  bool get isMuted => _isMuted;
  bool get isUserPaused => _isUserPaused;
  bool get isPlaying => _isPlaying;
  bool get isCrossfading => _isCrossfading;
  bool get isSilentFallback => _isSilentFallback;
  String? get statusMessage => _statusMessage;
  double get deckAVolume => _deckAVolume;
  double get deckBVolume => _deckBVolume;
  double get activeDeckVolume => _isDeckAActive ? _deckAVolume : _deckBVolume;
  double get idleDeckVolume => _isDeckAActive ? _deckBVolume : _deckAVolume;

  DeckAudioPlayer get _activeDeck => _isDeckAActive ? _deckA : _deckB;
  DeckAudioPlayer get _idleDeck => _isDeckAActive ? _deckB : _deckA;

  static Future<bool> _defaultAssetExistsChecker(String bundleAssetPath) async {
    try {
      final data = await rootBundle.load(bundleAssetPath);
      return data.lengthInBytes > 0;
    } catch (_) {
      return false;
    }
  }

  Future<void> _ensureInitialized() async {
    if (_initialized || _disposed) return;
    _initialized = true;
    try {
      await _deckA.setReleaseMode(ReleaseMode.loop);
      await _deckB.setReleaseMode(ReleaseMode.loop);
      await _deckA.setVolume(0.0);
      await _deckB.setVolume(0.0);
    } catch (_) {
      _enterSilentFallback('Audio engine unavailable; running in visual mode.');
    }
  }

  /// Starts playback on the active deck for [initialState].
  Future<void> start(
      [AdaptiveStressState initialState = AdaptiveStressState.calm]) async {
    if (_disposed) return;
    await _ensureInitialized();
    _currentState = initialState;

    if (_isUserPaused) {
      _isPlaying = false;
      if (!_disposed) notifyListeners();
      return;
    }

    final started = await _tryStartDeck(
      deck: _activeDeck,
      state: initialState,
      volume: _isMuted ? 0.0 : 1.0,
    );

    _setDeckVolumeValue(isDeckA: _isDeckAActive, volume: _isMuted ? 0.0 : 1.0);
    _setDeckVolumeValue(isDeckA: !_isDeckAActive, volume: 0.0);
    _isPlaying = started;
    if (!_disposed) notifyListeners();
  }

  /// Crossfades smoothly over 3.0s to the audio track for [nextState].
  Future<void> transitionTo(AdaptiveStressState nextState) async {
    if (_disposed) return;
    await _ensureInitialized();

    if (_isUserPaused) {
      _currentState = nextState;
      if (!_disposed) notifyListeners();
      return;
    }

    if (!_isPlaying && !_isCrossfading) {
      await start(nextState);
      return;
    }

    if (nextState == _currentState && !_isCrossfading) {
      return;
    }

    // Cancel any ongoing fade and pause whichever deck was fading out.
    if (_isCrossfading) {
      _fadeTimer?.cancel();
      _fadeTimer = null;
      try {
        await _idleDeck.setVolume(0.0);
        await _idleDeck.pause();
      } catch (_) {}
      _setDeckVolumeValue(isDeckA: !_isDeckAActive, volume: 0.0);
    }

    final outgoingDeck = _activeDeck;
    final incomingDeck = _idleDeck;
    final outgoingIsA = _isDeckAActive;
    final incomingIsA = !_isDeckAActive;
    final startOutgoingVol = outgoingIsA ? _deckAVolume : _deckBVolume;

    _currentState = nextState;

    // Start incoming track at volume 0.0 before ramping so playback has zero gaps.
    final incomingOk = await _tryStartDeck(
      deck: incomingDeck,
      state: nextState,
      volume: 0.0,
    );
    _setDeckVolumeValue(isDeckA: incomingIsA, volume: 0.0);

    if (!incomingOk) {
      // Silence outgoing deck cleanly if incoming track fell back to silent mode.
      try {
        await outgoingDeck.setVolume(0.0);
        await outgoingDeck.pause();
      } catch (_) {}
      _setDeckVolumeValue(isDeckA: outgoingIsA, volume: 0.0);
      _isDeckAActive = incomingIsA;
      _isCrossfading = false;
      if (!_disposed) notifyListeners();
      return;
    }

    _isCrossfading = true;
    _isDeckAActive = incomingIsA;
    if (!_disposed) notifyListeners();

    var step = 0;
    final totalSteps = crossfadeSteps < 1 ? 1 : crossfadeSteps;

    _fadeTimer = Timer.periodic(stepInterval, (timer) {
      if (_disposed) {
        timer.cancel();
        return;
      }

      step++;
      final progress = (step / totalSteps).clamp(0.0, 1.0);
      final targetCeiling = _isMuted ? 0.0 : 1.0;
      final incomingVol = targetCeiling * progress;
      final outgoingVol = startOutgoingVol * (1.0 - progress);

      _setDeckVolumeValue(isDeckA: incomingIsA, volume: incomingVol);
      _setDeckVolumeValue(isDeckA: outgoingIsA, volume: outgoingVol);

      unawaited(_safeSetVolume(incomingDeck, incomingVol));
      unawaited(_safeSetVolume(outgoingDeck, outgoingVol));

      if (step >= totalSteps) {
        timer.cancel();
        _fadeTimer = null;
        _isCrossfading = false;
        _setDeckVolumeValue(isDeckA: outgoingIsA, volume: 0.0);
        unawaited(_safeSetVolume(outgoingDeck, 0.0));
        unawaited(_safePause(outgoingDeck));
      }

      if (!_disposed) notifyListeners();
    });
  }

  /// Pauses adaptive audio playback until the user resumes.
  Future<void> pause() async {
    if (_disposed) return;
    _isUserPaused = true;
    _fadeTimer?.cancel();
    _fadeTimer = null;
    _isCrossfading = false;
    await _safeSetVolume(_idleDeck, 0.0);
    _setDeckVolumeValue(isDeckA: !_isDeckAActive, volume: 0.0);
    await _safePause(_idleDeck);
    await _safePause(_activeDeck);
    _isPlaying = false;
    if (!_disposed) notifyListeners();
  }

  /// Resumes adaptive audio playback for the current state.
  Future<void> resume() async {
    if (_disposed) return;
    _isUserPaused = false;
    await start(_currentState);
  }

  /// Toggles between playing and paused audio states.
  Future<void> togglePlayPause() async {
    if (_isPlaying || (!_isUserPaused && _isCrossfading)) {
      await pause();
    } else {
      await resume();
    }
  }

  /// Toggles mute while keeping playback synchronized.
  Future<void> toggleMute({void Function(bool muted)? onChanged}) async {
    await setMuted(!_isMuted);
    onChanged?.call(_isMuted);
  }

  /// Sets mute state explicitly (used on startup hydration and toggles).
  Future<void> setMuted(bool muted) async {
    _isMuted = muted;
    if (_disposed) return;

    if (!_isCrossfading) {
      final vol = _isMuted ? 0.0 : 1.0;
      _setDeckVolumeValue(isDeckA: _isDeckAActive, volume: vol);
      await _safeSetVolume(_activeDeck, vol);
    }
    notifyListeners();
  }

  Future<bool> _tryStartDeck({
    required DeckAudioPlayer deck,
    required AdaptiveStressState state,
    required double volume,
  }) async {
    final exists = await _assetExistsChecker(state.bundleAssetPath);
    if (!exists) {
      _enterSilentFallback(
        'Audio asset ${state.bundleAssetPath} missing; running silently.',
      );
      return false;
    }

    try {
      await deck.setVolume(volume);
      await deck.playAsset(state.audioplayersAssetPath);
      _isSilentFallback = false;
      _statusMessage = null;
      return true;
    } catch (_) {
      _enterSilentFallback(
        'Audio playback unavailable for ${state.label}; silent fallback active.',
      );
      return false;
    }
  }

  void _enterSilentFallback(String message) {
    _isSilentFallback = true;
    _statusMessage = message;
  }

  void _setDeckVolumeValue({required bool isDeckA, required double volume}) {
    if (isDeckA) {
      _deckAVolume = volume.clamp(0.0, 1.0);
    } else {
      _deckBVolume = volume.clamp(0.0, 1.0);
    }
  }

  Future<void> _safeSetVolume(DeckAudioPlayer deck, double volume) async {
    try {
      await deck.setVolume(volume.clamp(0.0, 1.0));
    } catch (_) {}
  }

  Future<void> _safePause(DeckAudioPlayer deck) async {
    try {
      await deck.pause();
    } catch (_) {}
  }

  @override
  void dispose() {
    _disposed = true;
    _fadeTimer?.cancel();
    _fadeTimer = null;
    unawaited(_deckA.dispose());
    unawaited(_deckB.dispose());
    super.dispose();
  }
}
