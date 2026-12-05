import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/theme/dashboard_tokens.dart';

/// One dashboard card (2026-12-04): the same shell for every widget on
/// the page, so headers line up across a row.
///
/// A title (a heading to screen readers), a subtitle of at most two
/// lines, one action at the right ("View all", a count), the body, and
/// an optional footer. A hairline under the header only where the body
/// runs to the card's edges: a table, a full-bleed list. The card itself
/// does not react to the pointer; what inside it can be pressed does.
class DashboardCard extends StatelessWidget {
  const DashboardCard({
    required this.title,
    required this.child,
    super.key,
    this.subtitle,
    this.trailing,
    this.footer,
    this.dividerUnderHeader = false,
    this.contentPadding,
  });

  final String title;
  final String? subtitle;

  /// The header's one action.
  final Widget? trailing;

  final Widget child;

  /// Under the body: "And 3 more →".
  final Widget? footer;

  final bool dividerUnderHeader;

  /// The body's padding; the card's own by default, zero for a table.
  final EdgeInsetsGeometry? contentPadding;

  static const double _pad = DashMetrics.cardPadding;

  @override
  Widget build(BuildContext context) {
    final trailing = this.trailing;
    final heading = _Heading(title: title, subtitle: subtitle);

    final header = Padding(
      padding: EdgeInsets.fromLTRB(
        _pad,
        _pad,
        _pad,
        dividerUnderHeader ? _pad - DashMetrics.headerGap : 0,
      ),
      // The action at the right while it fits beside the title; where it
      // does not, under it at the start (2026-12-04). Decided by the
      // card's own width, so "View all" stays up on a narrow window and
      // only a wide action (Insights' tabs) goes under.
      child: trailing == null
          ? heading
          : Wrap(
              alignment: WrapAlignment.spaceBetween,
              // Level with the title alone; with a note, at its top.
              crossAxisAlignment: subtitle == null
                  ? WrapCrossAlignment.center
                  : WrapCrossAlignment.start,
              spacing: DashMetrics.bodyGap,
              runSpacing: DashMetrics.headerGap * 2,
              children: [heading, trailing],
            ),
    );

    final footer = this.footer;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: DashColors.surface,
        borderRadius: BorderRadius.circular(DashMetrics.cardRadius),
        border: Border.all(color: DashColors.outline),
        boxShadow: DashShadows.rest,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(DashMetrics.cardRadius - 1),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            header,
            if (dividerUnderHeader)
              Divider(height: 1, thickness: 1, color: DashColors.divider),
            Flexible(
              child: Padding(
                padding:
                    contentPadding ??
                    EdgeInsets.fromLTRB(
                      _pad,
                      dividerUnderHeader ? _pad : DashMetrics.bodyGap,
                      _pad,
                      _pad,
                    ),
                child: child,
              ),
            ),
            if (footer != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(_pad, 0, _pad, _pad),
                child: footer,
              ),
          ],
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading({required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final subtitle = this.subtitle;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: DashText.sectionTitle),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: DashMetrics.headerGap),
          Text(
            subtitle,
            style: DashText.caption,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ],
    );
  }
}

/// A card header's "View all →" (2026-12-04): a quiet text button in the
/// primary colour, the arrow after the words.
class DashboardCardAction extends StatelessWidget {
  const DashboardCardAction({
    required this.label,
    required this.onPressed,
    super.key,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: onPressed,
    iconAlignment: IconAlignment.end,
    style: TextButton.styleFrom(
      foregroundColor: AppColors.primary,
      padding: const EdgeInsets.symmetric(
        horizontal: DashMetrics.controlGap,
        vertical: DashMetrics.headerGap,
      ),
      minimumSize: const Size(0, DashMetrics.control - 4),
      textStyle: DashText.button,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DashMetrics.controlRadius),
      ),
    ),
    icon: const Icon(
      Icons.arrow_forward_rounded,
      size: DashMetrics.controlIcon,
    ),
    label: Text(label),
  );
}
