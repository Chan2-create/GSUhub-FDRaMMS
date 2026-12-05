import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/theme/dashboard_tokens.dart';
import '../../../../shells/admin/dashboard/status_chip.dart';
import '../analytics_summary.dart';

/// "Average resolution time by month": a monthly trend with a readable
/// days axis and its points, in the Dashboard's series navy (restyled
/// 2026-12-05).
///
/// Hand-painted, like the dashboard's donut: one line and twelve points do not
/// justify a charting dependency, and a painter draws them as vectors, so
/// they stay sharp at any display density.
class ResolutionTrendChart extends StatelessWidget {
  const ResolutionTrendChart({required this.months, super.key});

  final List<MonthlyValue<double?>> months;

  /// "-72% Improvement" — the change from the first month with data to the
  /// last. Null with fewer than two such months.
  static ({String text, bool improved})? badgeFor(
    List<MonthlyValue<double?>> months,
  ) {
    final values = [for (final month in months) ?month.value];
    if (values.length < 2 || values.first <= 0) return null;
    final change = (values.last - values.first) / values.first * 100;
    final rounded = change.round();
    if (rounded == 0) return (text: 'No change', improved: true);
    return rounded < 0
        ? (text: '$rounded% Improvement', improved: true)
        : (text: '+$rounded% Slower', improved: false);
  }

  @override
  Widget build(BuildContext context) {
    final label = DateFormat('MMM');
    final yearLabel = DateFormat('yy');
    final described = months
        .map(
          (m) =>
              '${label.format(m.month)} '
              '${m.month.year} '
              '${m.value == null ? 'none completed' : '${m.value!.toStringAsFixed(1)} days'}',
        )
        .join(', ');

    return Semantics(
      label: 'Average resolution time by month: $described',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 176,
            width: double.infinity,
            child: CustomPaint(painter: _LinePainter(months: months)),
          ),
          const SizedBox(height: 15),
          Row(
            children: [
              const SizedBox(width: _LinePainter._axisWidth),
              for (final (i, month) in months.indexed)
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      // The year only where it starts, and on the first.
                      i == 0 || month.month.month == 1
                          ? "${label.format(month.month)} '${yearLabel.format(month.month)}"
                          : label.format(month.month),
                      textAlign: TextAlign.center,
                      style: DashText.caption.copyWith(
                        color: DashColors.toneInk(DashTone.ended),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The badge in the chart card's corner.
class ResolutionBadge extends StatelessWidget {
  const ResolutionBadge({
    required this.text,
    required this.improved,
    super.key,
  });

  final String text;
  final bool improved;

  @override
  Widget build(BuildContext context) => ToneChip(
    label: text[0].toUpperCase() + text.substring(1).toLowerCase(),
    tone: improved ? DashTone.done : DashTone.danger,
  );
}

class _LinePainter extends CustomPainter {
  const _LinePainter({required this.months});

  final List<MonthlyValue<double?>> months;

  static const double _axisWidth = 42;
  static const double _pointRadius = 4;
  static const double _plotVerticalPadding = 12;

  @override
  void paint(Canvas canvas, Size size) {
    final values = [for (final month in months) month.value];
    final present = [for (final value in values) ?value];
    if (present.isEmpty) return;

    final plot = Rect.fromLTRB(
      _axisWidth,
      _plotVerticalPadding,
      size.width,
      size.height - _plotVerticalPadding,
    );
    final maxValue = present.reduce((a, b) => a > b ? a : b);
    final step = _niceStep(maxValue / 4);
    final axisMaximum = (maxValue / step).ceil() * step;
    final chartMaximum = axisMaximum > 0 ? axisMaximum : step;

    final accent = DashColors.series.first;
    final grid = Paint()
      ..color = DashColors.divider
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..isAntiAlias = true;

    for (var i = 0; i <= 4; i++) {
      final value = chartMaximum * i / 4;
      final y = plot.bottom - plot.height * i / 4;
      final isBaseline = i == 0;
      canvas.drawLine(
        Offset(plot.left, y),
        Offset(plot.right, y),
        Paint()
          ..color = isBaseline ? DashColors.rule : grid.color
          ..strokeWidth = 1,
      );
      final tick = TextPainter(
        text: TextSpan(
          text: _formatTick(value),
          style: DashText.caption.copyWith(
            fontSize: 11,
            color: DashColors.toneInk(DashTone.ended),
          ),
        ),
        textDirection: ui.TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: _axisWidth - 7);
      tick.paint(
        canvas,
        Offset(_axisWidth - tick.width - 7, y - tick.height / 2),
      );
    }

    final points = <Offset?>[
      for (var i = 0; i < values.length; i++)
        values[i] == null
            ? null
            : Offset(
                plot.left + plot.width * (i + 0.5) / values.length,
                plot.bottom -
                    plot.height * (values[i]! / chartMaximum).clamp(0, 1),
              ),
    ];

    final line = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final segments = <List<Offset>>[];
    var segment = <Offset>[];
    for (final point in points) {
      if (point == null) {
        if (segment.isNotEmpty) segments.add(segment);
        segment = [];
      } else {
        segment.add(point);
      }
    }
    if (segment.isNotEmpty) segments.add(segment);

    for (final run in segments.where((points) => points.length > 1)) {
      final trend = _smooth(run);
      final area = Path.from(trend)
        ..lineTo(run.last.dx, plot.bottom)
        ..lineTo(run.first.dx, plot.bottom)
        ..close();
      canvas.drawPath(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              accent.withValues(alpha: 0.18),
              accent.withValues(alpha: 0),
            ],
          ).createShader(plot),
      );
      canvas.drawPath(trend, line);
    }

    for (final point in points.whereType<Offset>()) {
      canvas
        ..drawCircle(point, _pointRadius, Paint()..color = accent)
        ..drawCircle(
          point,
          _pointRadius,
          Paint()
            ..color = AppColors.surface
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.75,
        );
    }
  }

  static double _niceStep(double roughStep) {
    if (roughStep <= 0) return 1;
    final magnitude = math
        .pow(10, (math.log(roughStep) / math.ln10).floor())
        .toDouble();
    final normalized = roughStep / magnitude;
    final factor = normalized <= 1
        ? 1
        : normalized <= 2
        ? 2
        : normalized <= 5
        ? 5
        : 10;
    return factor * magnitude;
  }

  static String _formatTick(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toStringAsFixed(1);

  /// A Catmull-Rom curve through [points], as cubic Béziers — smooth like
  /// the design's line, and passing exactly through every month's value.
  static Path _smooth(List<Offset> points) {
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 0; i < points.length - 1; i++) {
      final p0 = i == 0 ? points[i] : points[i - 1];
      final p1 = points[i];
      final p2 = points[i + 1];
      final p3 = i + 2 < points.length ? points[i + 2] : p2;
      final c1 = p1 + (p2 - p0) / 6;
      final c2 = p2 - (p3 - p1) / 6;
      path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
    }
    return path;
  }

  @override
  bool shouldRepaint(_LinePainter oldDelegate) => oldDelegate.months != months;
}
