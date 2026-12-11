import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../../theme/adaptive_palette.dart';

/// Soft cool-spectrum background gradient so translucent frosted cards and
/// taskbars gently diffuse depth without introducing harsh contrast or warm hues.
class AdaptiveBackdrop extends StatelessWidget {
  const AdaptiveBackdrop({
    super.key,
    required this.palette,
    required this.child,
  });

  final AdaptivePalette palette;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(-0.4, -0.7),
          radius: 1.35,
          colors: <Color>[
            palette.ambientBackdropGlow,
            palette.background,
          ],
        ),
      ),
      child: child,
    );
  }
}

/// Reusable `7px` rounded translucent glass surface with `BackdropFilter` blur
/// and a border darker than the card interior.
class FrostedSurface extends StatelessWidget {
  const FrostedSurface({
    super.key,
    required this.palette,
    required this.child,
    this.padding,
    this.width,
    this.height,
    this.alignment,
    this.color,
    this.borderColor,
    this.borderWidth = 1.0,
    this.sigma = 8.0,
    this.topBorderOnly = false,
  });

  final AdaptivePalette palette;
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double? width;
  final double? height;
  final AlignmentGeometry? alignment;
  final Color? color;
  final Color? borderColor;
  final double borderWidth;
  final double sigma;
  final bool topBorderOnly;

  @override
  Widget build(BuildContext context) {
    final radius = topBorderOnly ? BorderRadius.zero : BorderRadius.circular(7);
    final resolvedColor = color ?? palette.translucentCard;
    final resolvedBorder = borderColor ?? palette.border;

    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
        child: Container(
          width: width,
          height: height,
          alignment: alignment,
          padding: padding,
          decoration: BoxDecoration(
            color: resolvedColor,
            borderRadius: topBorderOnly ? null : radius,
            border: topBorderOnly
                ? Border(
                    top: BorderSide(
                      color: resolvedBorder,
                      width: borderWidth,
                    ),
                  )
                : Border.all(
                    color: resolvedBorder,
                    width: borderWidth,
                  ),
          ),
          child: child,
        ),
      ),
    );
  }
}
