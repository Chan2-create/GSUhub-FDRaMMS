import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dashboard_tokens.dart';
import '../../../../core/widgets/motion.dart';

class ReportsDesktopReveal extends StatefulWidget {
  const ReportsDesktopReveal({
    required this.child,
    this.staggerIndex = 0,
    super.key,
  });

  final Widget child;
  final int staggerIndex;

  @override
  State<ReportsDesktopReveal> createState() => _ReportsDesktopRevealState();
}

class _ReportsDesktopRevealState extends State<ReportsDesktopReveal> {
  final _measurementKey = GlobalKey();
  ScrollPosition? _position;
  Timer? _stagger;
  bool _revealed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextPosition = Scrollable.maybeOf(context)?.position;
    if (identical(nextPosition, _position)) return;
    _position?.removeListener(_scheduleVisibilityCheck);
    _position = nextPosition;
    _position?.addListener(_scheduleVisibilityCheck);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_position == null) {
        _startReveal();
      } else {
        _checkVisibility();
      }
    });
  }

  @override
  void dispose() {
    _position?.removeListener(_scheduleVisibilityCheck);
    _stagger?.cancel();
    super.dispose();
  }

  void _scheduleVisibilityCheck() {
    if (_revealed || !mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkVisibility());
  }

  void _checkVisibility() {
    if (_revealed || !mounted) return;
    final object = _measurementKey.currentContext?.findRenderObject();
    final item = object is RenderBox && object.hasSize ? object : null;
    final position = _position;
    if (item == null || position == null) return;
    final viewport = RenderAbstractViewport.of(item);
    final itemTop =
        viewport.getOffsetToReveal(item, 0).offset - position.pixels;
    if (itemTop + item.size.height > 0 &&
        itemTop < position.viewportDimension) {
      _startReveal();
    }
  }

  void _startReveal() {
    if (_revealed || !mounted) return;
    final delay = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : DashMetrics.enterStagger * widget.staggerIndex;
    if (delay == Duration.zero) {
      setState(() => _revealed = true);
      return;
    }
    _stagger = Timer(delay, () {
      if (mounted) setState(() => _revealed = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final duration = motionDuration(context, DashMetrics.enterDuration);
    return IgnorePointer(
      ignoring: !_revealed,
      child: ExcludeFocus(
        excluding: !_revealed,
        child: TweenAnimationBuilder<double>(
          tween: Tween(
            begin: DashMetrics.enterOffset,
            end: _revealed ? 0 : DashMetrics.enterOffset,
          ),
          duration: duration,
          curve: DashMetrics.enterCurve,
          child: KeyedSubtree(key: _measurementKey, child: widget.child),
          builder: (context, offset, child) => Transform.translate(
            offset: Offset(0, offset),
            child: AnimatedOpacity(
              opacity: _revealed ? 1 : 0,
              duration: duration,
              curve: DashMetrics.enterCurve,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
