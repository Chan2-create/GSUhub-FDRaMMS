import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/app_spacing.dart';
import '../constants/app_text_styles.dart';
import '../constants/breakpoints.dart';
import 'motion.dart';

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
    this.contentPadding = const EdgeInsets.all(24),
    this.headerPadding = const EdgeInsets.fromLTRB(24, 18, 24, 16),
    this.dividerUnderHeader = false,
    this.titleStyle,
    this.subtitleStyle,
    this.headerColor,
    this.headerLeading,
  });

  /// How far the title and the content sit in from the card's sides.
  /// Rows that run edge to edge pad themselves by this, to line up with
  /// the title.
  static const double inset = 24;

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

  /// Optional supporting-text style for panels that need a more prominent
  /// subtitle.
  final TextStyle? subtitleStyle;

  /// A tinted title strip, as on Analytics' "Top Reported Issues".
  final Color? headerColor;

  /// Optional icon or badge shown beside the title and subtitle.
  final Widget? headerLeading;

  @override
  Widget build(BuildContext context) => _HoverPanel(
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

  Widget _heading() {
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title, style: titleStyle ?? AppTextStyles.sectionTitle),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(subtitle!, style: subtitleStyle ?? AppTextStyles.bodySmall),
        ],
      ],
    );
    final leading = headerLeading;
    if (leading == null) return heading;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        leading,
        const SizedBox(width: 12),
        Expanded(child: heading),
      ],
    );
  }
}

class _HoverPanel extends StatefulWidget {
  const _HoverPanel({required this.child});

  final Widget child;

  @override
  State<_HoverPanel> createState() => _HoverPanelState();
}

class _HoverPanelState extends State<_HoverPanel> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => setState(() => _hovered = true),
    onExit: (_) => setState(() => _hovered = false),
    child: AnimatedContainer(
      duration: motionDuration(context, const Duration(milliseconds: 180)),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.large,
        border: Border.all(
          color: _hovered
              ? AppColors.borderStrong.withValues(alpha: 0.85)
              : AppColors.border,
        ),
        boxShadow: _hovered ? AppShadows.subtleHover : AppShadows.subtle,
      ),
      child: widget.child,
    ),
  );
}
