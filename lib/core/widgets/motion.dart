import 'package:flutter/material.dart';

import '../constants/app_colors.dart';

/// The motion scale (2026-12-05; docs/design_system.md): three durations
/// and two curves, for everything that moves. Each through
/// [motionDuration], so none moves under reduced motion.
abstract final class AppMotion {
  /// A hover, a press, a colour change.
  static const Duration fast = Duration(milliseconds: 120);

  /// A tab, a page, an item appearing.
  static const Duration base = Duration(milliseconds: 180);

  /// A sheet, a dialog, a panel opening.
  static const Duration slow = Duration(milliseconds: 260);

  /// Things arriving and settling.
  static const Curve enter = Curves.easeOutCubic;

  /// Things moving from one place to another.
  static const Curve move = Curves.easeInOutCubic;
}

/// [normal], or no time at all when the person has asked their system for
/// reduced motion (2026-12-02). For implicit animations (AnimatedContainer
/// and the like), which do not read that setting themselves.
Duration motionDuration(BuildContext context, Duration normal) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : normal;

/// A thin bar that says something is loading (2026-12-02). It sweeps, or
/// under reduced motion stands still, part-filled, which says the same
/// without moving.
class LoadingBar extends StatelessWidget {
  const LoadingBar({
    super.key,
    this.color,
    this.height = 3,
    this.label = 'Loading',
  });

  final Color? color;
  final double height;

  /// What a screen reader says.
  final String label;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final color = this.color ?? AppColors.primary;
    return Semantics(
      label: label,
      liveRegion: true,
      child: LinearProgressIndicator(
        minHeight: height,
        color: color,
        value: still ? 0.4 : null,
        backgroundColor: still
            ? color.withValues(alpha: 0.2)
            : Colors.transparent,
      ),
    );
  }
}

/// Pages that change in under 200 ms (2026-12-02): the new one fades in,
/// rising a few pixels, and the old one is gone. None of it under reduced
/// motion.
///
/// With [pushed] given, only a navigator's first page fades: a tab of the
/// phone apps, which the bar at the bottom replaces. Pages pushed over a
/// tab (a report, Help) keep [pushed], the platform's own transition with
/// its back gesture. The route's length is then [pushed]'s, and the fade
/// still ends at [visible].
class QuickFadeTransitions extends PageTransitionsBuilder {
  const QuickFadeTransitions({this.pushed});

  final PageTransitionsBuilder? pushed;

  /// How long the fade takes.
  static const Duration visible = Duration(milliseconds: 180);
  static const Duration _reverse = Duration(milliseconds: 120);

  @override
  Duration get transitionDuration => pushed?.transitionDuration ?? visible;

  @override
  Duration get reverseTransitionDuration =>
      pushed?.reverseTransitionDuration ?? _reverse;

  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      pushed?.delegatedTransition;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final platform = pushed;
    if (platform != null && !route.isFirst) {
      return platform.buildTransitions(
        route,
        context,
        animation,
        secondaryAnimation,
        child,
      );
    }
    final total = transitionDuration.inMicroseconds;
    final end = total == 0
        ? 1.0
        : (visible.inMicroseconds / total).clamp(0.0, 1.0);
    final curved = CurvedAnimation(
      parent: animation,
      curve: Interval(0, end, curve: Curves.easeOutCubic),
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, 0.012),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }

  /// [base]'s page transitions with this one in front of each: every
  /// page fades ([fadeAll], the console), or only a navigator's first.
  static PageTransitionsTheme over(
    PageTransitionsTheme base, {
    required bool fadeAll,
  }) => PageTransitionsTheme(
    builders: {
      for (final platform in TargetPlatform.values)
        platform: QuickFadeTransitions(
          pushed: fadeAll ? null : base.builders[platform],
        ),
    },
  );
}

/// [child], a navigator, with [QuickFadeTransitions] for its pages.
class QuickFadePages extends StatelessWidget {
  const QuickFadePages({required this.child, super.key, this.fadeAll = true});

  final Widget child;

  /// Every page (the console), or only the first (the phone apps' tabs).
  final bool fadeAll;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        pageTransitionsTheme: QuickFadeTransitions.over(
          theme.pageTransitionsTheme,
          fadeAll: fadeAll,
        ),
      ),
      child: child,
    );
  }
}
