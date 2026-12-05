import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/dashboard_tokens.dart';

/// The dashboard's arrival (2026-12-04): each part fades in rising
/// [DashMetrics.enterOffset] px over [DashMetrics.enterDuration], the
/// next [DashMetrics.enterStagger] after the one above, the whole page in
/// under 400 ms. Once: a part already shown does not arrive again when
/// the period changes. Nothing moves under reduced motion.
class DashboardEnter extends StatefulWidget {
  const DashboardEnter({required this.index, required this.child, super.key});

  /// The part's place from the top: how long it waits.
  final int index;

  final Widget child;

  /// The most parts that wait; later ones arrive with the last of them,
  /// so the page never takes longer than 400 ms.
  static const int maxStaggered = 4;

  @override
  State<DashboardEnter> createState() => _DashboardEnterState();
}

class _DashboardEnterState extends State<DashboardEnter>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  Animation<double>? _progress;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null) return;
    if (MediaQuery.disableAnimationsOf(context)) return;
    final wait =
        DashMetrics.enterStagger *
        math.min(widget.index, DashboardEnter.maxStaggered);
    final total = wait + DashMetrics.enterDuration;
    final controller = AnimationController(vsync: this, duration: total);
    _controller = controller;
    _progress = CurvedAnimation(
      parent: controller,
      curve: Interval(
        wait.inMicroseconds / total.inMicroseconds,
        1,
        curve: DashMetrics.enterCurve,
      ),
    );
    controller.forward();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress = _progress;
    if (progress == null) return widget.child;
    return AnimatedBuilder(
      animation: progress,
      builder: (context, child) => Opacity(
        opacity: progress.value,
        child: Transform.translate(
          offset: Offset(0, DashMetrics.enterOffset * (1 - progress.value)),
          child: child,
        ),
      ),
      child: widget.child,
    );
  }
}

/// A chart drawing itself in, once, over [DashMetrics.chartDuration]:
/// [builder] gets 0 to 1. At once, 1, under reduced motion.
class ChartReveal extends StatelessWidget {
  const ChartReveal({required this.builder, super.key, this.child});

  final ValueWidgetBuilder<double> builder;
  final Widget? child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : DashMetrics.chartDuration,
    curve: DashMetrics.chartCurve,
    builder: builder,
    child: child,
  );
}

/// [child], a bar, wiped in from its start as [progress] goes 0 to 1:
/// laid out at full width and clipped, so nothing inside is squeezed.
class BarWipe extends StatelessWidget {
  const BarWipe({required this.progress, required this.child, super.key});

  final double progress;
  final Widget child;

  @override
  Widget build(BuildContext context) => progress >= 1
      ? child
      // The outer Align loosens a tight width (an Expanded's), without
      // which the inner one's widthFactor would do nothing.
      : Align(
          alignment: AlignmentDirectional.centerStart,
          child: ClipRect(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: progress,
              child: child,
            ),
          ),
        );
}
