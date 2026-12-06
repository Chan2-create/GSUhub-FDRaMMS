import 'package:flutter/widgets.dart';

import '../constants/app_spacing.dart';

/// The sign-in and landing pages' three widths (2026-12-04). The console
/// keeps its own steps in `Breakpoints` (720 and 1200).
enum ScreenSize {
  /// Under 600.
  mobile,

  /// 600 to 1024.
  tablet,

  /// Over 1024.
  desktop;

  static const double tabletFrom = 600;
  static const double desktopFrom = 1024;

  /// Widest a page's content runs, on any screen.
  static const double contentMaxWidth = 1200;

  static ScreenSize of(double width) => width >= desktopFrom
      ? desktop
      : width >= tabletFrom
      ? tablet
      : mobile;

  bool get isMobile => this == mobile;
  bool get isDesktop => this == desktop;

  /// A page's side margin at this size.
  double get gutter => switch (this) {
    mobile => AppSpacing.xl,
    tablet => AppSpacing.xxl,
    desktop => AppSpacing.xxxl,
  };
}

/// Builds for the [ScreenSize] of the room it is given (not the window's),
/// so a section placed in a narrow column lays itself out as narrow.
class ResponsiveBuilder extends StatelessWidget {
  const ResponsiveBuilder({required this.builder, super.key});

  final Widget Function(BuildContext context, ScreenSize size) builder;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) =>
        builder(context, ScreenSize.of(constraints.maxWidth)),
  );
}
