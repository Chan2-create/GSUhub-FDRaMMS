import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import '../constants/app_spacing.dart';
import '../constants/app_text_styles.dart';
import 'motion.dart';
import 'themed_svg.dart';

/// A KPI's change against the previous period, as the chip in an Analytics
/// tile shows it (Figma `85:3654`).
class StatTrend {
  const StatTrend({
    required this.text,
    required this.isIncrease,
    required this.isFavourable,
  });

  /// "+12%", "-0.8 days", "-2".
  final String text;

  /// Which way the arrow points.
  final bool isIncrease;

  /// Whether the change is good news.
  final bool isFavourable;
}

/// Responsive grid for [StatCard] rows that keeps cards in the same row at an
/// equal height across all admin console pages.
class StatCardGrid extends StatelessWidget {
  const StatCardGrid({
    required this.cards,
    super.key,
    this.maxColumns = 4,
    this.gap = 20,
  });

  final List<Widget> cards;
  final int maxColumns;
  final double gap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth >= 960
          ? maxColumns
          : constraints.maxWidth >= 500
          ? 2.clamp(1, maxColumns)
          : 1;

      if (columns == 1) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < cards.length; i++) ...[
              if (i > 0) SizedBox(height: gap),
              cards[i],
            ],
          ],
        );
      }

      final rows = <List<Widget>>[];
      for (var i = 0; i < cards.length; i += columns) {
        rows.add(cards.sublist(i, (i + columns).clamp(0, cards.length)));
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var r = 0; r < rows.length; r++) ...[
            if (r > 0) SizedBox(height: gap),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var c = 0; c < columns; c++) ...[
                    if (c > 0) SizedBox(width: gap),
                    Expanded(
                      child: c < rows[r].length
                          ? rows[r][c]
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      );
    },
  );
}

/// Unified summary card shared across all admin console screens (Dashboard,
/// Damage Reports, Work Orders, Inventory, Maintenance Personnel, Analytics).
///
/// Renders one consistent card geometry: a 4px semantic left accent rule, 14px
/// rounded corners, 1px hairline border, soft ambient elevation, top-right
/// tinted icon badge, crisp tabular value, and optional bottom metadata
/// (trend, note, progress bar, or alert pill).
class StatCard extends StatelessWidget {
  const StatCard({
    required this.label,
    required Color this.accent,
    super.key,
    this.value,
    this.valueText,
    this.unit,
    this.subtitle,
    this.subtitleColor,
    this.valueColor,
    this.definition,
    this.isLoading = false,
    this.hasError = false,
    this.icon,
    this.footer,
    this.onTap,
    this.alert,
  }) : iconAsset = null,
       trend = null,
       footnote = null,
       progress = null;

  /// Personnel metric tile, rendered in the unified card design.
  const StatCard.metric({
    required this.label,
    super.key,
    this.iconAsset,
    this.icon,
    this.accent,
    this.value,
    this.subtitle,
    this.subtitleColor,
    this.definition,
    this.isLoading = false,
    this.hasError = false,
  }) : footer = null,
       onTap = null,
       alert = null,
       valueText = null,
       unit = null,
       trend = null,
       footnote = null,
       progress = null,
       valueColor = null;

  /// Analytics KPI tile, rendered in the unified card design.
  const StatCard.kpi({
    required this.label,
    super.key,
    this.iconAsset,
    this.icon,
    this.accent,
    this.value,
    this.valueText,
    this.unit,
    this.trend,
    this.footnote,
    this.progress,
    this.valueColor,
    this.definition,
    this.isLoading = false,
    this.hasError = false,
  }) : subtitle = null,
       subtitleColor = null,
       footer = null,
       onTap = null,
       alert = null;

  final String label;

  /// The count. Null renders a placeholder dash — used for the error state
  /// and while unset.
  final int? value;

  /// A pre-formatted value, for metrics that are not counts ("4.2h", "₱10,000").
  /// Takes precedence over [value]; null falls back to it.
  final String? valueText;

  /// Optional unit shown baseline-aligned next to [valueText] (e.g. "days").
  final String? unit;

  /// Optional short line under the value (e.g. "Across 1 material").
  final String? subtitle;

  /// Optional override color for [subtitle].
  final Color? subtitleColor;

  /// Overrides the value color (e.g. red for overdue / low stock warnings).
  final Color? valueColor;

  /// How the number is computed, shown as a tooltip on the card.
  final String? definition;

  /// Left semantic accent bar and icon badge tint.
  final Color? accent;

  /// Optional Material icon shown in the top-right tinted badge.
  final IconData? icon;

  /// Legacy SVG icon asset fallback when [icon] is not supplied.
  final String? iconAsset;

  final StatTrend? trend;

  /// Comparison note shown alongside [trend] (e.g. "vs last month").
  final String? footnote;

  /// 0.0–1.0 draws a slim progress bar (e.g. Completion Rate).
  final double? progress;

  final bool isLoading;
  final bool hasError;

  /// Optional bottom widget (e.g. [TrendLine]).
  final Widget? footer;

  /// Opens what the number counts: the card becomes interactive with hover.
  final VoidCallback? onTap;

  /// When set, displays a warning pill and subtle warm surface tint.
  final String? alert;

  @override
  Widget build(BuildContext context) {
    final card = _buildUnifiedCard();
    final text = definition;
    return text == null ? card : Tooltip(message: text, child: card);
  }

  Widget _buildUnifiedCard() {
    final alerting = alert != null && !isLoading && !hasError;
    final rule = alerting
        ? AppColors.statusWorkingInk
        : (accent ?? valueColor ?? AppColors.statAccentTotal);
    final bottomNote = subtitle ?? footnote;
    final hasTrend = trend != null && !isLoading && !hasError;
    final hasProgress = progress != null;
    final hasFooter = footer != null && !isLoading && !hasError;
    final hasBottomSection =
        alerting ||
        hasTrend ||
        hasProgress ||
        hasFooter ||
        (bottomNote != null && bottomNote.isNotEmpty);

    final baseBorder = alerting
        ? AppColors.statusWorkingInk.withValues(alpha: 0.55)
        : AppColors.cardOutline;
    final tap = onTap;

    return _HoverSurface(
      cursor: tap != null ? SystemMouseCursors.click : MouseCursor.defer,
      builder: (context, hovered) {
        final duration = motionDuration(
          context,
          const Duration(milliseconds: 160),
        );
        final reduced = MediaQuery.disableAnimationsOf(context);
        final borderColor = hovered
            ? Color.lerp(baseBorder, rule, 0.45)!
            : baseBorder;

        final body = IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AnimatedContainer(
                duration: duration,
                curve: Curves.easeOutCubic,
                width: hovered ? 5 : 4,
                color: rule,
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 18, 16),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  label,
                                  style: AppTextStyles.statLabel.copyWith(
                                    color: AppColors.textSecondary,
                                    fontSize: 13,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 6),
                                _valueRow(
                                  AppTextStyles.statValue.copyWith(
                                    color: valueColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (alerting ||
                              icon != null ||
                              iconAsset != null) ...[
                            const SizedBox(width: 12),
                            ExcludeSemantics(
                              child: _trailingIcon(
                                alerting: alerting,
                                color: rule,
                                hovered: hovered,
                                duration: duration,
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (hasBottomSection) ...[
                        const SizedBox(height: 12),
                        if (hasProgress) ...[
                          _ProgressBar(
                            fraction: isLoading || hasError ? 0 : progress!,
                            color: rule,
                          ),
                          if (hasTrend ||
                              (bottomNote != null &&
                                  bottomNote.isNotEmpty)) ...[
                            const SizedBox(height: 8),
                            _bottomMeta(
                              alerting: alerting,
                              hasTrend: hasTrend,
                              bottomNote: bottomNote,
                              hasFooter: hasFooter,
                            ),
                          ],
                        ] else
                          _bottomMeta(
                            alerting: alerting,
                            hasTrend: hasTrend,
                            bottomNote: bottomNote,
                            hasFooter: hasFooter,
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        );

        return AnimatedContainer(
          duration: duration,
          curve: Curves.easeOutCubic,
          constraints: const BoxConstraints(minHeight: 122),
          transform: hovered && !reduced
              ? Matrix4.translationValues(0, -2, 0)
              : Matrix4.identity(),
          decoration: BoxDecoration(
            color: alerting
                ? AppColors.statusWorkingFill.withValues(
                    alpha: hovered ? 0.6 : 0.45,
                  )
                : AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor),
            boxShadow: hovered ? AppShadows.cardHover : AppShadows.card,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(13),
            child: tap == null
                ? body
                : Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      onTap: tap,
                      hoverColor: Colors.transparent,
                      splashColor: rule.withValues(alpha: 0.08),
                      child: body,
                    ),
                  ),
          ),
        );
      },
    );
  }

  Widget _trailingIcon({
    required bool alerting,
    required Color color,
    required bool hovered,
    required Duration duration,
  }) {
    if (alerting || icon != null) {
      return AnimatedContainer(
        duration: duration,
        curve: Curves.easeOutCubic,
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: color.withValues(
            alpha: hovered
                ? (alerting ? 0.22 : 0.20)
                : (alerting ? 0.14 : 0.12),
          ),
          borderRadius: BorderRadius.circular(10),
        ),
        child: AnimatedScale(
          duration: duration,
          curve: Curves.easeOutCubic,
          scale: hovered ? 1.06 : 1.0,
          child: Icon(
            alerting ? Icons.warning_amber_rounded : icon,
            size: 20,
            color: color,
          ),
        ),
      );
    }
    return SvgPicture.asset(colorMapper: themedSvgColors, iconAsset!);
  }

  Widget _bottomMeta({
    required bool alerting,
    required bool hasTrend,
    required String? bottomNote,
    required bool hasFooter,
  }) => Wrap(
    spacing: 8,
    runSpacing: 6,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      if (alerting)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: AppColors.statusWorkingFill,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: AppColors.statusWorkingInk.withValues(alpha: 0.3),
            ),
          ),
          child: Text(
            alert!,
            style: AppTextStyles.statLabel.copyWith(
              color: AppColors.statusWorkingInk,
              fontWeight: FontWeight.w700,
              fontSize: 11,
            ),
          ),
        ),
      if (hasTrend) _TrendChip(trend: trend!),
      if (bottomNote != null && bottomNote.isNotEmpty)
        Text(
          bottomNote,
          style: AppTextStyles.bodySmall.copyWith(
            color: subtitleColor ?? AppColors.textMuted,
            fontWeight: subtitleColor != null ? FontWeight.w600 : null,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      if (hasFooter) footer!,
    ],
  );

  Widget _valueRow(TextStyle style) {
    final unitText = unit;
    if (unitText == null || isLoading || hasError || _text == null) {
      return _value(style, spinnerSize: 30);
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Flexible(child: _value(style, spinnerSize: 30)),
        const SizedBox(width: 5),
        Text(unitText, style: AppTextStyles.kpiUnit),
      ],
    );
  }

  String? get _text => valueText ?? (value == null ? null : '$value');

  Widget _value(TextStyle style, {required double spinnerSize}) {
    if (isLoading) {
      return SizedBox(
        height: spinnerSize,
        width: spinnerSize,
        child: const Padding(
          padding: EdgeInsets.all(4),
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    final text = _text;
    if (hasError || text == null) {
      return Text('—', style: style.copyWith(color: AppColors.textFaint));
    }
    return Text(
      text,
      style: style,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

class _HoverSurface extends StatefulWidget {
  const _HoverSurface({required this.builder, this.cursor = MouseCursor.defer});

  final Widget Function(BuildContext context, bool hovered) builder;
  final MouseCursor cursor;

  @override
  State<_HoverSurface> createState() => _HoverSurfaceState();
}

class _HoverSurfaceState extends State<_HoverSurface> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: widget.cursor,
    onEnter: (_) => setState(() => _hovered = true),
    onExit: (_) => setState(() => _hovered = false),
    child: widget.builder(context, _hovered),
  );
}

class _TrendChip extends StatelessWidget {
  const _TrendChip({required this.trend});

  final StatTrend trend;

  @override
  Widget build(BuildContext context) {
    final background = trend.isFavourable
        ? AppColors.trendGoodBackground
        : AppColors.trendBadBackground;
    final foreground = trend.isFavourable
        ? AppColors.trendGoodForeground
        : AppColors.trendBadForeground;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SvgPicture.asset(
            colorMapper: themedSvgColors,
            trend.isIncrease
                ? 'assets/icons/trend_up.svg'
                : 'assets/icons/trend_down.svg',
            colorFilter: ColorFilter.mode(foreground, BlendMode.srcIn),
          ),
          const SizedBox(width: 4),
          Text(
            trend.text,
            style: AppTextStyles.trendChip.copyWith(color: foreground),
          ),
        ],
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.fraction, required this.color});

  final double fraction;
  final Color color;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(999),
    child: SizedBox(
      width: double.infinity,
      height: 7,
      child: ColoredBox(
        color: AppColors.trackBackground,
        child: FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: fraction.clamp(0.0, 1.0),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              borderRadius: const BorderRadius.all(Radius.circular(999)),
            ),
          ),
        ),
      ),
    ),
  );
}

/// "↑ 2 vs last week" under a dashboard tile (2026-12-01): the change in a
/// count against the period before.
class TrendLine extends StatelessWidget {
  const TrendLine({
    required this.current,
    required this.previous,
    required this.versus,
    this.upIsGood,
    super.key,
  });

  final int current;
  final int previous;

  /// "last week".
  final String versus;

  /// True when more is good news, false when it is bad, null when it is
  /// neither.
  final bool? upIsGood;

  @override
  Widget build(BuildContext context) {
    final delta = current - previous;
    final good = upIsGood;
    final color = delta == 0 || good == null
        ? AppColors.textSecondary
        : (delta > 0) == good
        ? AppColors.statusCompletedInk
        : AppColors.statusRejectedInk;
    final text = delta == 0
        ? 'No change vs $versus'
        : '${delta.abs()} vs $versus';
    final arrow = delta > 0
        ? Icons.arrow_upward_rounded
        : delta < 0
        ? Icons.arrow_downward_rounded
        : Icons.remove_rounded;
    final spoken = delta == 0
        ? 'No change versus $versus'
        : '${delta > 0 ? 'Up' : 'Down'} ${delta.abs()} versus $versus';
    return Semantics(
      label: spoken,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(arrow, size: 14, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              style: AppTextStyles.statLabel.copyWith(
                color: color,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
