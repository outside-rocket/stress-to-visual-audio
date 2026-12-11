import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mestra/models/biometric_snapshot.dart';
import 'package:mestra/services/audio_crossfader.dart';

class _FakeDeckPlayer implements DeckAudioPlayer {
  final List<double> volumeHistory = <double>[];
  final List<String> playedAssets = <String>[];
  ReleaseMode? releaseMode;
  int pauseCount = 0;
  bool throwOnPlay = false;

  @override
  Future<void> dispose() async {}

  @override
  Future<void> pause() async {
    pauseCount++;
  }

  @override
  Future<void> playAsset(String assetPath) async {
    if (throwOnPlay) {
      throw Exception('Simulated audio decode failure');
    }
    playedAssets.add(assetPath);
  }

  @override
  Future<void> setReleaseMode(ReleaseMode mode) async {
    releaseMode = mode;
  }

  @override
  Future<void> setVolume(double volume) async {
    volumeHistory.add(volume);
  }

  @override
  Future<void> stop() async {}
}

void main() {
  group('AudioCrossfader', () {
    test('crossfades across dual decks and pauses outgoing deck at 0.0',
        () async {
      final deckA = _FakeDeckPlayer();
      final deckB = _FakeDeckPlayer();
      final crossfader = AudioCrossfader(
        deckA: deckA,
        deckB: deckB,
        assetExistsChecker: (_) async => true,
        crossfadeSteps: 5,
        stepInterval: const Duration(milliseconds: 10),
      );

      await crossfader.start(AdaptiveStressState.calm);
      expect(deckA.releaseMode, ReleaseMode.loop);
      expect(deckB.releaseMode, ReleaseMode.loop);
      expect(deckA.playedAssets, ['audio/calm.mp3']);
      expect(crossfader.deckAVolume, 1.0);
      expect(crossfader.deckBVolume, 0.0);

      await crossfader.transitionTo(AdaptiveStressState.moderate);
      expect(deckB.playedAssets, ['audio/moderate_blue.mp3']);
      expect(crossfader.isCrossfading, isTrue);

      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(crossfader.isCrossfading, isFalse);
      expect(crossfader.deckAVolume, 0.0);
      expect(crossfader.deckBVolume, 1.0);
      expect(deckA.pauseCount, 1);

      crossfader.dispose();
    });

    test('enters silent fallback gracefully if asset is missing', () async {
      final deckA = _FakeDeckPlayer();
      final deckB = _FakeDeckPlayer();
      final crossfader = AudioCrossfader(
        deckA: deckA,
        deckB: deckB,
        assetExistsChecker: (_) async => false,
      );

      await crossfader.start(AdaptiveStressState.calm);
      expect(crossfader.isSilentFallback, isTrue);
      expect(crossfader.isPlaying, isFalse);
      expect(crossfader.statusMessage, contains('missing'));

      crossfader.dispose();
    });

    test('enters silent fallback gracefully if player throws on play', () async {
      final deckA = _FakeDeckPlayer()..throwOnPlay = true;
      final deckB = _FakeDeckPlayer();
      final crossfader = AudioCrossfader(
        deckA: deckA,
        deckB: deckB,
        assetExistsChecker: (_) async => true,
      );

      await crossfader.start(AdaptiveStressState.stressed);
      expect(crossfader.isSilentFallback, isTrue);
      expect(crossfader.isPlaying, isFalse);

      crossfader.dispose();
    });

    test('supports pause/resume and defers playback while user-paused',
        () async {
      final deckA = _FakeDeckPlayer();
      final deckB = _FakeDeckPlayer();
      final crossfader = AudioCrossfader(
        deckA: deckA,
        deckB: deckB,
        assetExistsChecker: (_) async => true,
      );

      await crossfader.start(AdaptiveStressState.calm);
      expect(crossfader.isPlaying, isTrue);
      expect(crossfader.isUserPaused, isFalse);

      await crossfader.togglePlayPause();
      expect(crossfader.isPlaying, isFalse);
      expect(crossfader.isUserPaused, isTrue);
      expect(deckA.pauseCount, greaterThanOrEqualTo(1));

      // State changes while paused update currentState without playing audio.
      await crossfader.transitionTo(AdaptiveStressState.moderate);
      expect(crossfader.currentState, AdaptiveStressState.moderate);
      expect(crossfader.isPlaying, isFalse);

      await crossfader.togglePlayPause();
      expect(crossfader.isPlaying, isTrue);
      expect(crossfader.isUserPaused, isFalse);
      expect(deckA.playedAssets.last, 'audio/moderate_blue.mp3');

      crossfader.dispose();
    });
  });
}
