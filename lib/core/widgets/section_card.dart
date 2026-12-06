import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/app_spacing.dart';
import '../constants/app_typography.dart';
import '../constants/breakpoints.dart';

/// Bordered white panel with a heading and an optional trailing action —
/// the container shared by "Recent Reports", "Reports by Category",
/// "Recent Activity" and "Open Reports by Priority".
class SectionCard extends StatelessWidget {
  const SectionCard({
    required this.title,
    required this.child,
    super.key,
    this.subtitle,
    this.trailing,
    this.contentPadding = const EdgeInsets.fromLTRB(inset, 4, inset, inset),
    this.headerPadding = const EdgeInsets.fromLTRB(inset, 18, inset, 14),
    this.dividerUnderHeader = false,
    this.titleStyle,
    this.headerColor,
  });

  /// How far the title and the content sit in from the card's sides.
  /// Rows that run edge to edge (contentPadding zero) pad themselves by
  /// this, to line up with the title.
  static const double inset = 20;

  final String title;
  final String? subtitle;

  /// Right-aligned header slot — "View All", a legend, a toggle.
  final Widget? trailing;

  final Widget child;
  final EdgeInsets contentPadding;
  final EdgeInsets headerPadding;

  /// The Recent Reports table rules off its header; the chart cards do
  /// not.
  final bool dividerUnderHeader;

  /// Analytics sets its chart titles lighter and larger (Figma `85:4030`).
  final TextStyle? titleStyle;

  /// A tinted title strip, as on Analytics' "Top Reported Issues".
  final Color? headerColor;

  @override
  // The design system's card (2026-12-05): the surface, a hairline
  // border, a resting shadow, the 12-pixel radius.
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: AppRadius.large,
      border: Border.all(color: AppColors.border),
      boxShadow: AppShadows.resting,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: double.infinity,
          padding: headerPadding,
          decoration: BoxDecoration(
            color: headerColor,
            borderRadius: headerColor == null
                ? null
                : const BorderRadius.vertical(
                    top: Radius.circular(AppRadius.lg),
                  ),
            border: dividerUnderHeader
                ? Border(bottom: BorderSide(color: AppColors.borderSubtle))
                : null,
          ),
          // On a phone the header's control goes under the title rather
          // than squeezing it. Decided by the window, not a LayoutBuilder:
          // Analytics sets these cards in an IntrinsicHeight.
          child: trailing != null && Breakpoints.isCompact(context)
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [_heading(), const SizedBox(height: 12), ?trailing],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _heading()),
                    ?trailing,
                  ],
                ),
        ),
        Flexible(
          child: Padding(padding: contentPadding, child: child),
        ),
      ],
    ),
  );

  Widget _heading() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Semantics(
        header: true,
        child: Text(title, style: titleStyle ?? AppType.title),
      ),
      if (subtitle != null) ...[
        const SizedBox(height: 2),
        Text(subtitle!, style: AppType.bodySmall),
      ],
    ],
  );
}
