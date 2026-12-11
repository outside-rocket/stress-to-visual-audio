import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../models/biometric_snapshot.dart';
import '../../theme/adaptive_palette.dart';

/// Shared builder driving continuous `Color.lerp` transitions for both
/// biomarker stress score (`2500ms`, `Curves.easeInOutCubic`) and
/// ambient Light/Dark polarity (`650ms`, `Curves.easeInOutCubic`) without
/// resetting curve velocity on every 1-second EMA update.
class AdaptivePaletteBuilder extends StatefulWidget {
  const AdaptivePaletteBuilder({
    super.key,
    required this.smoothedScore,
    required this.polarity,
    required this.builder,
  });

  final double smoothedScore;
  final ThemePolarity polarity;
  final Widget Function(BuildContext context, AdaptivePalette palette) builder;

  @override
  State<AdaptivePaletteBuilder> createState() => _AdaptivePaletteBuilderState();
}

class _AdaptivePaletteBuilderState extends State<AdaptivePaletteBuilder>
    with TickerProviderStateMixin {
  late final AnimationController _scoreController;
  late final AnimationController _darkController;

  late double _scoreBegin;
  late double _scoreEnd;
  late double _currentScoreT;
  Curve _scoreCurve = Curves.easeInOutCubic;

  late double _darkBegin;
  late double _darkEnd;
  late double _currentDarkBlend;

  @override
  void initState() {
    super.initState();
    _scoreBegin = (widget.smoothedScore / 100.0).clamp(0.0, 1.0);
    _scoreEnd = _scoreBegin;
    _currentScoreT = _scoreBegin;

    _darkBegin = widget.polarity == ThemePolarity.dark ? 1.0 : 0.0;
    _darkEnd = _darkBegin;
    _currentDarkBlend = _darkBegin;

    _scoreController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2500),
    )..addListener(() {
        final t = _scoreCurve.transform(_scoreController.value);
        _currentScoreT = _scoreBegin + (_scoreEnd - _scoreBegin) * t;
      });

    _darkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    )..addListener(() {
        final t = Curves.easeInOutCubic.transform(_darkController.value);
        _currentDarkBlend = _darkBegin + (_darkEnd - _darkBegin) * t;
      });
  }

  @override
  void didUpdateWidget(covariant AdaptivePaletteBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);

    final nextScoreT = (widget.smoothedScore / 100.0).clamp(0.0, 1.0);
    if ((nextScoreT - _scoreEnd).abs() > 0.002) {
      final wasAnimating = _scoreController.isAnimating;
      _scoreBegin = _currentScoreT;
      _scoreEnd = nextScoreT;
      // Preserve smooth easeInOutCubic from rest, and easeOutCubic when
      // seamlessly retargeting mid-flight during continuous EMA ticks.
      _scoreCurve = wasAnimating ? Curves.easeOutCubic : Curves.easeInOutCubic;
      unawaited(_scoreController.forward(from: 0.0));
    }

    final nextDark = widget.polarity == ThemePolarity.dark ? 1.0 : 0.0;
    if ((nextDark - _darkEnd).abs() > 0.001) {
      _darkBegin = _currentDarkBlend;
      _darkEnd = nextDark;
      unawaited(_darkController.forward(from: 0.0));
    }
  }

  @override
  void dispose() {
    _scoreController.dispose();
    _darkController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[_scoreController, _darkController]),
      builder: (context, _) {
        final palette = AdaptivePalette.fromNormalizedScore(
          _currentScoreT,
          darkBlend: _currentDarkBlend,
        );
        return widget.builder(context, palette);
      },
    );
  }
}
