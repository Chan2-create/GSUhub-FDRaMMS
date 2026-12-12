import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'dashboard_strings.dart';
import 'models.dart';

/// A section of the dashboard: a 1px border, a 6px radius, no elevation
/// and no shadow. Its head holds the title, an optional line under it, and
/// whatever controls the section has, at the end, or below the title when
/// the section is narrow.
class DashboardSection extends StatelessWidget {
  const DashboardSection({
    required this.title,
    required this.child,
    this.subtitle,
    this.trailing,
    super.key,
  });

  final String title;
  final String? subtitle;

  /// Controls at the head's end: a filter, tabs.
  final Widget? trailing;
  final Widget child;

  /// Narrower than this, the controls go under the title.
  static const double _stackBelow = 520;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = DashboardColors.of(context);
    final heading = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: theme.textTheme.titleSmall),
        if (subtitle != null) ...[
          const SizedBox(height: 2),
          Text(subtitle!, style: theme.textTheme.bodySmall?.tabular),
        ],
      ],
    );
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border.all(color: colors.border),
        borderRadius: BorderRadius.circular(DashboardMetrics.radius),
      ),
      clipBehavior: Clip.antiAlias,
      // Hover and ink in the section paint on this, not under it.
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: trailing == null
                  ? heading
                  : LayoutBuilder(
                      builder: (context, constraints) =>
                          constraints.maxWidth < _stackBelow
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                heading,
                                const SizedBox(height: 10),
                                trailing!,
                              ],
                            )
                          : Row(
                              children: [
                                heading,
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Align(
                                    alignment: AlignmentDirectional.centerEnd,
                                    child: trailing,
                                  ),
                                ),
                              ],
                            ),
                    ),
            ),
            const Divider(),
            child,
          ],
        ),
      ),
    );
  }
}

/// A status as a 6px dot and its word, with no chip behind it. Given a
/// width, the word ends in an ellipsis rather than overflow; given none,
/// it takes its natural width.
class StatusText extends StatelessWidget {
  const StatusText({required this.label, required this.tone, super.key});

  final String label;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = DashboardColors.of(context).tone(tone, theme.colorScheme);
    return LayoutBuilder(
      builder: (context, constraints) {
        final word = Text(
          label,
          style: theme.textTheme.bodyMedium,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
        );
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ToneDot(color: color),
            const SizedBox(width: 6),
            if (constraints.hasBoundedWidth) Flexible(child: word) else word,
          ],
        );
      },
    );
  }
}

/// A row's second line on a narrow screen: its status, then the rest on
/// one line.
class CompactMeta extends StatelessWidget {
  const CompactMeta({required this.status, required this.parts, super.key});

  final Widget status;
  final List<String> parts;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      status,
      const SizedBox(width: 10),
      Expanded(
        child: Text(
          parts.join(DashboardStrings.metaSeparator),
          style: Theme.of(context).textTheme.bodySmall?.tabular,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    ],
  );
}

/// A small round mark of a colour.
class ToneDot extends StatelessWidget {
  const ToneDot({required this.color, super.key});

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: DashboardMetrics.dot,
    height: DashboardMetrics.dot,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

/// A person's initials in a 24px neutral circle.
class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar({required this.initials, super.key});

  final String initials;

  @override
  Widget build(BuildContext context) {
    final colors = DashboardColors.of(context);
    return CircleAvatar(
      radius: DashboardMetrics.avatar / 2,
      backgroundColor: colors.avatarFill,
      child: Text(
        initials,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: colors.avatarInk),
      ),
    );
  }
}

/// A person's avatar and name, or a muted word when there is no one.
class PersonCell extends StatelessWidget {
  const PersonCell({
    required this.name,
    required this.initials,
    required this.emptyLabel,
    super.key,
  });

  final String? name;
  final String initials;

  /// Shown, muted, when [name] is null.
  final String emptyLabel;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final who = name;
    if (who == null) {
      return Text(emptyLabel, style: text.bodySmall);
    }
    return Row(
      children: [
        InitialsAvatar(initials: initials),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            who,
            style: text.bodyMedium,
            maxLines: 2,
            softWrap: true,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

/// Counts side by side as one 8px bar: each slice as wide as its share,
/// 1px apart, square at the ends. Empty slices take no room.
class StackedBar extends StatelessWidget {
  const StackedBar({required this.counts, super.key});

  final List<StatusCount> counts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = DashboardColors.of(context);
    final shown = counts.where((c) => c.count > 0).toList();
    if (shown.isEmpty) {
      return Container(
        height: DashboardMetrics.barHeight,
        color: theme.colorScheme.surfaceContainerHighest,
      );
    }
    return SizedBox(
      height: DashboardMetrics.barHeight,
      child: Row(
        children: [
          for (var i = 0; i < shown.length; i++) ...[
            if (i > 0) const SizedBox(width: DashboardMetrics.barGap),
            Expanded(
              flex: shown[i].count,
              child: Container(
                color: colors.tone(shown[i].tone, theme.colorScheme),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
