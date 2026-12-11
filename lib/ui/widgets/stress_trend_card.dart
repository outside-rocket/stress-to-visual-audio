import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../models/biometric_snapshot.dart';
import '../../theme/adaptive_palette.dart';
import '../../theme/adaptive_typography.dart';
import 'frosted_surface.dart';

/// Displays persisted Day / Week / Month composite stress trends on the
/// main dashboard using a smooth cool-spectrum area chart.
class StressTrendCard extends StatelessWidget {
  const StressTrendCard({
    super.key,
    required this.palette,
    required this.selectedRange,
    required this.samples,
    required this.stats,
    required this.onRangeChanged,
  });

  final AdaptivePalette palette;
  final HistoryRange selectedRange;
  final List<BiometricHistorySample> samples;
  final HistoryStatistics stats;
  final ValueChanged<HistoryRange> onRangeChanged;

  @override
  Widget build(BuildContext context) {
    return FrostedSurface(
      palette: palette,
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.show_chart_rounded,
                  size: 18, color: palette.textAccent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Stress & Load History',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: palette.bodyText,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              Text(
                selectedRange.subtitle,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: palette.mutedText,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: HistoryRange.values.map((range) {
              final isSelected = range == selectedRange;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    right: range == HistoryRange.month ? 0 : 8,
                  ),
                  child: InkWell(
                    onTap: () => onRangeChanged(range),
                    borderRadius: BorderRadius.circular(7),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? palette.pillBackground
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(
                          color: isSelected
                              ? palette.textAccent
                              : palette.border,
                          width: isSelected ? 1.4 : 1.0,
                        ),
                      ),
                      child: Text(
                        range.label,
                        style:
                            Theme.of(context).textTheme.labelMedium?.copyWith(
                                  color: palette.bodyText,
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          if (samples.length < 2)
            _EmptyTrendBox(palette: palette, range: selectedRange)
          else ...[
            SizedBox(
              height: 142,
              width: double.infinity,
              child: Row(
                children: [
                  Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      _AxisLabel(palette: palette, text: '100'),
                      _AxisLabel(palette: palette, text: '65'),
                      _AxisLabel(palette: palette, text: '38'),
                      _AxisLabel(palette: palette, text: '0'),
                    ],
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: CustomPaint(
                      painter: _TrendLinePainter(
                        samples: samples,
                        range: selectedRange,
                        lineColor: palette.textAccent,
                        gridColor: palette.border,
                      ),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(left: 28),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _AxisLabel(
                    palette: palette,
                    text: _formatTimeLabel(samples.first.timestamp),
                  ),
                  _AxisLabel(
                    palette: palette,
                    text: _formatTimeLabel(samples.last.timestamp),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _StatPill(
                  palette: palette,
                  label: 'Avg',
                  value: stats.sampleCount > 0
                      ? stats.avgScore.toStringAsFixed(1)
                      : '--',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatPill(
                  palette: palette,
                  label: 'Peak',
                  value: stats.sampleCount > 0
                      ? stats.maxScore.toStringAsFixed(1)
                      : '--',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatPill(
                  palette: palette,
                  label: 'Calm %',
                  value: stats.sampleCount > 0
                      ? '${stats.calmPercent.toStringAsFixed(0)}%'
                      : '--',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatTimeLabel(DateTime ts) {
    if (selectedRange == HistoryRange.day) {
      final hh = ts.hour.toString().padLeft(2, '0');
      final mm = ts.minute.toString().padLeft(2, '0');
      return '$hh:$mm';
    }
    return '${ts.day}/${ts.month}';
  }
}

class _AxisLabel extends StatelessWidget {
  const _AxisLabel({required this.palette, required this.text});

  final AdaptivePalette palette;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: AdaptiveTypography.biometricNumber(
        Theme.of(context).textTheme.labelSmall,
        color: palette.mutedText,
      ).copyWith(fontSize: 10.5),
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({
    required this.palette,
    required this.label,
    required this.value,
  });

  final AdaptivePalette palette;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: palette.pillBackground,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: palette.mutedText,
                  fontWeight: FontWeight.w600,
                ),
          ),
          Text(
            value,
            style: AdaptiveTypography.biometricNumber(
              Theme.of(context).textTheme.labelMedium,
              color: palette.bodyText,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyTrendBox extends StatelessWidget {
  const _EmptyTrendBox({
    required this.palette,
    required this.range,
  });

  final AdaptivePalette palette;
  final HistoryRange range;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 22),
      decoration: BoxDecoration(
        color: palette.pillBackground,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: palette.border),
      ),
      child: Text(
        'Recording ${range.subtitle.toLowerCase()} locally. Connect your watch or open the Developer flask icon to simulate / load 30-day history.',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: palette.mutedText,
              height: 1.4,
            ),
      ),
    );
  }
}

class _TrendLinePainter extends CustomPainter {
  _TrendLinePainter({
    required this.samples,
    required this.range,
    required this.lineColor,
    required this.gridColor,
  });

  final List<BiometricHistorySample> samples;
  final HistoryRange range;
  final Color lineColor;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (samples.length < 2 || size.width <= 0 || size.height <= 0) return;

    final gridPaint = Paint()
      ..color = gridColor.withValues(alpha: 0.45)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    // Reference lines for Moderate (38) and Stressed (65) boundaries.
    for (final threshold in [0.0, 38.0, 65.0, 100.0]) {
      final y = size.height * (1.0 - (threshold / 100.0));
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final firstMs = samples.first.timestamp.millisecondsSinceEpoch.toDouble();
    final lastMs = samples.last.timestamp.millisecondsSinceEpoch.toDouble();
    final spanMs = math.max(1.0, lastMs - firstMs);

    final points = <Offset>[];
    for (var i = 0; i < samples.length; i++) {
      final s = samples[i];
      final xRatio = lastMs == firstMs
          ? i / (samples.length - 1)
          : (s.timestamp.millisecondsSinceEpoch - firstMs) / spanMs;
      final x = (xRatio * size.width).clamp(0.0, size.width);
      final y =
          (size.height * (1.0 - (s.smoothedScore.clamp(0.0, 100.0) / 100.0)))
              .clamp(0.0, size.height);
      points.add(Offset(x, y));
    }

    final linePath = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final prev = points[i - 1];
      final curr = points[i];
      final midX = (prev.dx + curr.dx) / 2.0;
      linePath.cubicTo(midX, prev.dy, midX, curr.dy, curr.dx, curr.dy);
    }

    final fillPath = Path.from(linePath)
      ..lineTo(points.last.dx, size.height)
      ..lineTo(points.first.dx, size.height)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          lineColor.withValues(alpha: 0.28),
          lineColor.withValues(alpha: 0.02),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    canvas.drawPath(fillPath, fillPaint);

    final strokePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    canvas.drawPath(linePath, strokePaint);

    // Highlight latest point.
    final dotPaint = Paint()..color = lineColor;
    canvas.drawCircle(points.last, 3.8, dotPaint);
  }

  @override
  bool shouldRepaint(covariant _TrendLinePainter oldDelegate) {
    return oldDelegate.samples != samples ||
        oldDelegate.lineColor != lineColor ||
        oldDelegate.gridColor != gridColor ||
        oldDelegate.range != range;
  }
}
