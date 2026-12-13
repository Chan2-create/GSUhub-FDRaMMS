import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/app_text_styles.dart';
import '../constants/app_typography.dart';
import '../constants/breakpoints.dart';
import '../constants/damage_categories.dart';

/// One slice of the category donut.
class CategorySlice {
  const CategorySlice({
    required this.label,
    required this.count,
    required this.share,
    this.category,
    this.notActedOn = 0,
  });

  final String label;
  final int count;

  /// 0.0–1.0 share of the total.
  final double share;

  /// The category counted; null for the reports not yet classified.
  final DamageCategory? category;

  /// Of [count], those no administrator has acted on yet: Pending or
  /// Under Review (2026-12-13, the GSU Administrator's feedback, "how many
  /// Electrical reports have had no action").
  final int notActedOn;
}

/// "Reports by Category" donut with a centre total and detailed share bars.
/// The dashboard highlights the leading category and adapts the chart to
/// the available card width (Figma node `196:591`).
///
/// Hand-drawn with a [CustomPainter] rather than pulling in a charting
/// package: this is one static ring with no axes, tooltips or animation,
/// and a dependency would bring far more surface area than the ~40 lines
/// it replaces.
///
/// Shared since 2.C: Analytics draws the same ring, smaller, with its
/// legend beside it and each slice's share spelled out (Figma `85:4046`).
/// Colours are dealt by rank in both, so the same data reads the same on
/// both screens.
class CategoryDonut extends StatelessWidget {
  const CategoryDonut({required this.slices, super.key})
    : _beside = false,
      _dashboard = false,
      availableWidth = null;

  /// The Analytics layout: a 160px ring with the legend to its right.
  const CategoryDonut.besideLegend({required this.slices, super.key})
    : _beside = true,
      _dashboard = false,
      availableWidth = null;

  const CategoryDonut.dashboard({
    required this.slices,
    required this.availableWidth,
    super.key,
  }) : _beside = false,
       _dashboard = true;

  final List<CategorySlice> slices;
  final bool _beside;
  final bool _dashboard;
  final double? availableWidth;

  static const double _size = 192;
  static const double _strokeWidth = 32;
  static const double _besideSize = 160;
  static const double _besideStrokeWidth = 20;
  static const double _dashboardSize = 208;
  static const double _dashboardStrokeWidth = 34;

  int get _total => slices.fold<int>(0, (sum, slice) => sum + slice.count);

  @override
  // The dashboard also considers its assigned card width; Analytics uses
  // the window because its card can be inside an IntrinsicHeight.
  Widget build(BuildContext context) {
    if (_dashboard) {
      final width = availableWidth;
      final hasRoom = width == null || width >= 420;
      if (slices.isEmpty) return _stacked();
      return _dashboardContent(
        beside: hasRoom && !Breakpoints.isCompact(context),
      );
    }
    return _beside && !Breakpoints.isCompact(context)
        ? _besideLegend()
        : _stacked();
  }

  Widget _dashboardContent({required bool beside}) {
    final chart = SizedBox.square(
      dimension: _dashboardSize,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size.square(_dashboardSize),
            painter: _DonutPainter(
              slices: slices,
              strokeWidth: _dashboardStrokeWidth,
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('$_total', style: AppTextStyles.chartCenterValue),
              Text('TOTAL', style: AppTextStyles.captionUpper),
            ],
          ),
        ],
      ),
    );
    final highlight = _LeadingCategoryCard(slices: slices, total: _total);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (beside)
          Row(
            children: [
              chart,
              const SizedBox(width: 16),
              Expanded(child: highlight),
            ],
          )
        else
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [chart, const SizedBox(height: 16), highlight],
          ),
        const SizedBox(height: 20),
        Container(height: 1, color: AppColors.borderSubtle),
        const SizedBox(height: 16),
        _CategoryBreakdown(slices: slices),
      ],
    );
  }

  Widget _besideLegend() => Row(
    children: [
      SizedBox.square(
        dimension: _besideSize,
        child: Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(
              size: const Size.square(_besideSize),
              painter: _DonutPainter(
                slices: slices,
                strokeWidth: _besideStrokeWidth,
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('$_total', style: AppType.headline),
                Text('TOTAL', style: AppTextStyles.chartAxisLabel),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(width: 32),
      Expanded(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < slices.length; i++) ...[
              if (i > 0) const SizedBox(height: 12),
              _ShareRow(slice: slices[i], color: colorFor(i)),
            ],
          ],
        ),
      ),
    ],
  );

  Widget _stacked() {
    final total = _total;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: _size,
          height: _size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: const Size.square(_size),
                painter: _DonutPainter(
                  slices: slices,
                  strokeWidth: _strokeWidth,
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('$total', style: AppType.headline),
                  Text('TOTAL', style: AppTextStyles.captionUpper),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        _Legend(slices: slices),
      ],
    );
  }

  /// Colour for the slice at [index], wrapping to a neutral once the
  /// palette is exhausted.
  static Color colorFor(int index) => index < AppColors.categorySeries.length
      ? AppColors.categorySeries[index]
      : AppColors.categoryOther;
}

class _LeadingCategoryCard extends StatelessWidget {
  const _LeadingCategoryCard({required this.slices, required this.total});

  final List<CategorySlice> slices;
  final int total;

  @override
  Widget build(BuildContext context) {
    final leadingCount = slices.fold<int>(
      0,
      (highest, slice) => slice.count > highest ? slice.count : highest,
    );
    final leaders = slices
        .where((slice) => slice.count == leadingCount)
        .toList();
    final tied = leaders.length > 1;
    final leader = leaders.first;
    final share = (leader.share * 100).round();
    final countLabel =
        '$leadingCount ${leadingCount == 1 ? 'report' : 'reports'}';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        border: Border.all(color: AppColors.borderSubtle),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            tied ? 'TOP CATEGORIES' : 'TOP CATEGORY',
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.textMuted,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            tied ? '${leaders.length} categories tied' : leader.label,
            style: AppTextStyles.sectionTitle.copyWith(
              fontSize: 14,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            tied
                ? '$countLabel each · shared lead'
                : '$countLabel · $share% of $total',
            style: AppTextStyles.bodySmall.copyWith(fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _CategoryBreakdown extends StatelessWidget {
  const _CategoryBreakdown({required this.slices});

  final List<CategorySlice> slices;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              'Category breakdown',
              style: AppTextStyles.sectionTitle.copyWith(fontSize: 15),
            ),
          ),
          Text(
            '${slices.length} categories',
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.textMuted,
              fontSize: 12,
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      for (var i = 0; i < slices.length; i++) ...[
        if (i > 0) const SizedBox(height: 12),
        _CategoryBreakdownRow(
          slice: slices[i],
          color: CategoryDonut.colorFor(i),
        ),
      ],
    ],
  );
}

class _CategoryBreakdownRow extends StatelessWidget {
  const _CategoryBreakdownRow({required this.slice, required this.color});

  final CategorySlice slice;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final percentage = (slice.share * 100).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                slice.label,
                style: AppTextStyles.legendLabel.copyWith(
                  color: AppColors.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${slice.count} ${slice.count == 1 ? 'report' : 'reports'}',
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: slice.share,
                  minHeight: 6,
                  backgroundColor: AppColors.trackBackground,
                  valueColor: AlwaysStoppedAnimation<Color>(color),
                  semanticsLabel: '${slice.label} share of reports',
                  semanticsValue: '$percentage%',
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 38,
              child: Text(
                '$percentage%',
                textAlign: TextAlign.end,
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _DonutPainter extends CustomPainter {
  const _DonutPainter({required this.slices, required this.strokeWidth});

  final List<CategorySlice> slices;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(
      strokeWidth / 2,
      strokeWidth / 2,
      size.width - strokeWidth,
      size.height - strokeWidth,
    );

    // Starts at 12 o'clock and runs clockwise, matching the design.
    var startAngle = -math.pi / 2;

    for (var i = 0; i < slices.length; i++) {
      final sweep = slices[i].share * 2 * math.pi;
      canvas.drawArc(
        rect,
        startAngle,
        // A hairline gap between slices keeps adjacent colours legible
        // without a separate divider stroke. Not applied to a single
        // full-circle slice, which would otherwise show a notch.
        slices.length == 1 ? sweep : sweep - 0.02,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..color = CategoryDonut.colorFor(i),
      );
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter oldDelegate) =>
      oldDelegate.slices != slices || oldDelegate.strokeWidth != strokeWidth;
}

class _Legend extends StatelessWidget {
  const _Legend({required this.slices});

  final List<CategorySlice> slices;

  // One entry per row, each label whole (2026-12-01): two columns in the
  // dashboard's 300-pixel card cut "Air Conditioning (25%)" to "Air
  // Conditioni…". A long label wraps under itself; nothing is cut off.
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < slices.length; i++) ...[
        if (i > 0) const SizedBox(height: 12),
        _LegendEntry(slice: slices[i], color: CategoryDonut.colorFor(i)),
      ],
    ],
  );
}

class _LegendEntry extends StatelessWidget {
  const _LegendEntry({required this.slice, required this.color});

  final CategorySlice slice;
  final Color color;

  /// "Electrical — 4 (36%)".
  static String textOf(CategorySlice slice) =>
      '${slice.label} — ${slice.count} (${(slice.share * 100).round()}%)';

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          textOf(slice),
          style: AppTextStyles.legendLabel.copyWith(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            height: 20 / 14,
          ),
        ),
      ),
    ],
  );
}

/// A legend row in the Analytics layout: square key, name, and the share
/// right-aligned.
class _ShareRow extends StatelessWidget {
  const _ShareRow({required this.slice, required this.color});

  final CategorySlice slice;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          slice.label,
          style: AppType.body,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      const SizedBox(width: 8),
      Text('${(slice.share * 100).round()}%', style: AppType.label),
    ],
  );
}
