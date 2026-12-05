import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../constants/app_colors.dart';
import '../constants/app_spacing.dart';
import '../constants/app_typography.dart';
import 'app_card.dart';
import 'badges.dart';
import 'feedback_states.dart';
import 'themed_svg.dart';

/// A KPI's change against the previous period, as the chip in the corner
/// of an Analytics tile shows it (Figma `85:3654`).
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

  /// Whether the change is good news. Fewer overdue jobs is a decrease that
  /// is favourable; more reports is an increase that is not, necessarily —
  /// the caller decides, since only it knows what the number measures.
  final bool isFavourable;
}

enum _StatCardStyle { dashboard, metric, kpi }

/// Summary tile — a large number with a caption.
///
/// Three layouts from three frames, sharing one set of behaviour: a
/// spinner while loading, a dash (never a zero) when the number cannot be
/// read, and an optional tooltip explaining how the number is computed.
///
/// - [StatCard.new] — the dashboard's tile, a coloured rule down its left
///   edge (Figma `196:571`).
/// - [StatCard.metric] — the Personnel tile: caption over value, icon in
///   the corner (Figma `201:4684`).
/// - [StatCard.kpi] — the Analytics tile: icon and trend chip, caption,
///   value, then a footnote or progress bar (Figma `85:3650`).
class StatCard extends StatelessWidget {
  const StatCard({
    required this.label,
    required Color this.accent,
    super.key,
    this.value,
    this.valueText,
    this.definition,
    this.isLoading = false,
    this.hasError = false,
    this.icon,
    this.footer,
    this.onTap,
    this.alert,
  }) : _style = _StatCardStyle.dashboard,
       iconAsset = null,
       unit = null,
       trend = null,
       footnote = null,
       footnoteColor = null,
       progress = null,
       valueColor = null;

  /// Personnel metric tile. With an [accent], the border takes that colour
  /// and thickens on the left, as AVAILABLE NOW and ON TASK do.
  const StatCard.metric({
    required this.label,
    required String this.iconAsset,
    super.key,
    this.accent,
    this.value,
    this.definition,
    this.isLoading = false,
    this.hasError = false,
  }) : _style = _StatCardStyle.metric,
       icon = null,
       footer = null,
       onTap = null,
       alert = null,
       valueText = null,
       unit = null,
       trend = null,
       footnote = null,
       footnoteColor = null,
       progress = null,
       valueColor = null;

  /// Analytics KPI tile.
  const StatCard.kpi({
    required this.label,
    required String this.iconAsset,
    super.key,
    this.value,
    this.valueText,
    this.unit,
    this.trend,
    this.footnote,
    this.footnoteColor,
    this.progress,
    this.valueColor,
    this.definition,
    this.isLoading = false,
    this.hasError = false,
  }) : _style = _StatCardStyle.kpi,
       accent = null,
       icon = null,
       footer = null,
       onTap = null,
       alert = null;

  final _StatCardStyle _style;

  final String label;

  /// The count. Null renders a placeholder dash — used for the error state
  /// and while unset.
  final int? value;

  /// A pre-formatted value, for metrics that are not counts ("4.2h").
  /// Takes precedence over [value]; null falls back to it.
  final String? valueText;

  /// How the number is computed, shown as a tooltip on the card. Metrics
  /// whose definition is a judgement call — what "response time" measures
  /// from and to — should carry one, so the figure can be defended.
  final String? definition;

  /// The dashboard tile's left rule, or a metric tile's border.
  final Color? accent;

  /// The metric tile's corner icon, or the KPI tile's icon tile. Drawn at
  /// the SVG's own size.
  final String? iconAsset;

  /// Text after a KPI value, smaller — "days".
  final String? unit;

  final StatTrend? trend;

  /// The KPI tile's last line — "vs last month".
  final String? footnote;

  /// Overrides the footnote's colour, for a line that is a warning
  /// ("2 overdue").
  final Color? footnoteColor;

  /// 0.0–1.0 fills a progress bar in place of the footnote.
  final double? progress;

  /// Overrides the KPI value colour, for a number that is a warning in
  /// itself (PENDING / OVERDUE draws it red).
  final Color? valueColor;

  final bool isLoading;
  final bool hasError;

  /// The dashboard tile's icon, beside its number (2026-12-01).
  final IconData? icon;

  /// A line under the dashboard tile's caption: its [TrendLine].
  final Widget? footer;

  /// Opens what the number counts (2026-12-01): the tile becomes a
  /// button, with a hand cursor, hover and focus.
  final VoidCallback? onTap;

  /// When set, the tile asks for action: a warning fill and border, a
  /// warning icon and this text ("Action needed"). Null draws it plainly.
  final String? alert;

  @override
  Widget build(BuildContext context) {
    final card = switch (_style) {
      _StatCardStyle.dashboard => _dashboardCard(),
      _StatCardStyle.metric => _metricCard(),
      _StatCardStyle.kpi => _kpiCard(),
    };
    final text = definition;
    return text == null ? card : Tooltip(message: text, child: card);
  }

  // --- dashboard (196:571; redrawn 2026-12-05) ---
  //
  // The icon on its tinted tile, the number large, the caption under it,
  // then the trend. A tile that asks for action says so in words, with a
  // warning badge and edge, never by colour alone.

  Widget _dashboardCard() {
    final alerting = alert != null && !isLoading && !hasError;
    final ink = alerting ? AppColors.warning : (accent ?? AppColors.primary);
    return AppCard(
      onTap: onTap,
      accent: alerting ? AppColors.warning : null,
      padding: AppSpacing.cardCompact,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 96),
        child: Column(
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
                        style: AppType.label.copyWith(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      _value(AppType.display, spinnerSize: 30),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                IconTile(
                  icon: alerting
                      ? Icons.warning_amber_rounded
                      : (icon ?? Icons.insights_rounded),
                  color: ink,
                ),
              ],
            ),
            if (alerting) ...[
              const SizedBox(height: AppSpacing.sm),
              AppBadge(
                label: alert!,
                tone: NoticeTone.warning,
                icon: Icons.priority_high_rounded,
              ),
            ],
            if (footer != null && !isLoading && !hasError) ...[
              const SizedBox(height: AppSpacing.sm),
              footer!,
            ],
          ],
        ),
      ),
    );
  }

  // --- metric (201:4684; redrawn 2026-12-05) ---

  Widget _metricCard() => AppCard(
    accent: accent,
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label.toUpperCase(),
                style: AppType.caps,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: AppSpacing.sm),
              _value(AppType.display, spinnerSize: 30),
            ],
          ),
        ),
        SizedBox(
          width: 40,
          height: 40,
          child: FittedBox(
            child: SvgPicture.asset(colorMapper: themedSvgColors, iconAsset!),
          ),
        ),
      ],
    ),
  );

  // --- kpi (85:3650; redrawn 2026-12-05) ---

  Widget _kpiCard() {
    final bar = progress;
    final note = footnote;
    final trendChip = trend;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 40,
                height: 40,
                child: FittedBox(
                  child: SvgPicture.asset(
                    colorMapper: themedSvgColors,
                    iconAsset!,
                  ),
                ),
              ),
              const Spacer(),
              if (trendChip != null && !isLoading && !hasError)
                _TrendChip(trend: trendChip),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            label.toUpperCase(),
            style: AppType.caps,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: AppSpacing.xs),
          _kpiValueRow(),
          if (bar != null) ...[
            const SizedBox(height: AppSpacing.md),
            _ProgressBar(fraction: isLoading || hasError ? 0 : bar),
          ] else if (note != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              note,
              style: AppType.bodySmall.copyWith(color: footnoteColor),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }

  Widget _kpiValueRow() {
    final style = AppType.display.copyWith(color: valueColor);
    final unitText = unit;
    if (unitText == null || isLoading || hasError || _text == null) {
      return _value(style, spinnerSize: 40);
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        _value(style, spinnerSize: 40),
        const SizedBox(width: 4),
        Text(unitText, style: AppType.bodySmall),
      ],
    );
  }

  // --- shared ---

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
      // A dash rather than a zero: "we could not read this" and "there are
      // none" are different facts, and showing 0 for the former would be a
      // lie the administrator acts on.
      return Text('—', style: style.copyWith(color: AppColors.textFaint));
    }
    return Text(text, style: style);
  }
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: AppRadius.pill,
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
            style: AppType.caps.copyWith(color: foreground, letterSpacing: 0),
          ),
        ],
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.fraction});

  final double fraction;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: AppRadius.pill,
    // Full width, stated, for the same reason as Analytics' building bars:
    // in a loose parent the fill would shrink the track to its own width.
    child: SizedBox(
      width: double.infinity,
      height: 6,
      child: ColoredBox(
        color: AppColors.trackBackground,
        child: FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: fraction.clamp(0.0, 1.0),
          child: const DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.progressFill,
              borderRadius: BorderRadius.all(Radius.circular(AppRadius.lg)),
            ),
          ),
        ),
      ),
    ),
  );
}

/// "↑ 2 vs last week" under a dashboard tile (2026-12-01): the change in a
/// count against the period before. The arrow and the words always say
/// which way it went; the colour only adds to them, green or red where a
/// rise is plainly good or bad ([upIsGood]), grey where it is neither.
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
  /// neither (more reports filed is not good or bad in itself).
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
              style: AppType.bodySmall.copyWith(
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
