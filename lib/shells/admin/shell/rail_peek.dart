import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/theme/app_type_scale.dart';
import '../../../core/theme/shell_tokens.dart';

/// The folded sidebar's peek (2026-12-11, the GSU Administrator's request,
/// after Instagram's web rail): with the pointer on any icon, every
/// destination's name appears at once, each beside its own icon, with no
/// panel behind them. Moving off the icons,
/// or opening the sidebar, puts them away.
///
/// One per sidebar. The nav list and each name report the pointer here; a
/// short wait on the way in keeps the pointer crossing the rail from
/// flashing them, and a short one on the way out lets it move from an
/// icon onto its name.
class RailPeek extends ChangeNotifier {
  /// How long the pointer rests on the icons before the names appear.
  static const Duration wait = Duration(milliseconds: 120);

  /// How long they stay once the pointer has left.
  static const Duration linger = Duration(milliseconds: 160);

  bool _shown = false;
  Timer? _timer;

  /// Whether the names are out.
  bool get shown => _shown;

  /// The pointer is on the icons or on the names.
  void enter() {
    _timer?.cancel();
    _timer = _shown ? null : Timer(wait, () => _set(true));
  }

  /// The pointer has left them.
  void exit() {
    _timer?.cancel();
    _timer = _shown ? Timer(linger, () => _set(false)) : null;
  }

  /// Puts them away now: the sidebar opened.
  void close() {
    _timer?.cancel();
    _timer = null;
    _set(false);
  }

  void _set(bool shown) {
    _timer = null;
    if (_shown == shown) return;
    _shown = shown;
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

/// One destination's name in the peek (2026-12-12: the name alone, no
/// description): no box, only the word.
///
///   ▍ Dashboard
///
/// A thin rule ties it to the icon, in the accent for the page shown and
/// under the pointer, fainter otherwise. A dense halo of the page's own
/// colour hides whatever lies under the word, so it reads over text and
/// charts without a panel.
class RailPeekLabel extends StatelessWidget {
  const RailPeekLabel({
    required this.label,
    this.active = false,
    this.hovered = false,
    this.enabled = true,
    super.key,
  });

  final String label;

  /// The page shown now.
  final bool active;

  /// Under the pointer, here or on its icon.
  final bool hovered;

  /// Dimmed when the destination is not available.
  final bool enabled;

  static const double _ruleWidth = 2;
  static const double _ruleGap = 10;

  @override
  Widget build(BuildContext context) {
    final accent = SidebarColors.activeInk;
    final line = Container(
      padding: const EdgeInsetsDirectional.only(start: _ruleGap),
      decoration: BoxDecoration(
        border: BorderDirectional(
          start: BorderSide(
            color: active || hovered ? accent : accent.withValues(alpha: 0.3),
            width: _ruleWidth,
          ),
        ),
      ),
      child: Text(
        label,
        maxLines: 1,
        softWrap: false,
        style: AppTypeScale.titleSmall.copyWith(
          fontSize: 14,
          height: 1.6,
          fontWeight: FontWeight.w700,
          color: active ? accent : AppColors.textPrimary,
          shadows: _halo(AppColors.pageBackground),
        ),
      ),
    );
    return enabled
        ? line
        : Opacity(opacity: ShellMetrics.disabledOpacity, child: line);
  }

  /// The page's colour, stacked close and wide around each letter until it
  /// is nearly solid, so the word reads over anything beneath it.
  static List<Shadow> _halo(Color page) => [
    for (final blur in const [1.0, 1.0, 2.0, 2.0, 4.0, 4.0, 8.0, 8.0, 14.0])
      Shadow(color: page, blurRadius: blur),
  ];
}

/// The soft fade behind the peek's names (2026-12-12): one band from the
/// rail's edge, the page's own colour fading out past the longest name,
/// and softly at its top and bottom, so the names read over the page
/// without a box. It fades in as it is built, fades out when the peek
/// closes and then calls [onHidden], and takes no pointer.
class RailPeekFade extends StatefulWidget {
  const RailPeekFade({
    required this.peek,
    required this.height,
    required this.onHidden,
    super.key,
  });

  final RailPeek peek;

  /// As tall as the list of names, read as the names come out, after
  /// the list has been laid out.
  final double Function() height;

  /// Faded out: the sidebar takes it off the screen.
  final VoidCallback onHidden;

  /// From the rail's edge to where the fade is gone.
  static const double width = 300;

  @override
  State<RailPeekFade> createState() => _RailPeekFadeState();
}

class _RailPeekFadeState extends State<RailPeekFade>
    with SingleTickerProviderStateMixin {
  late final AnimationController _opacity = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 160),
  )..addStatusListener(_onStatus);

  @override
  void initState() {
    super.initState();
    widget.peek.addListener(_onPeek);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _opacity.duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 160);
    _onPeek();
  }

  @override
  void didUpdateWidget(RailPeekFade old) {
    super.didUpdateWidget(old);
    if (old.peek != widget.peek) {
      old.peek.removeListener(_onPeek);
      widget.peek.addListener(_onPeek);
    }
  }

  @override
  void dispose() {
    widget.peek.removeListener(_onPeek);
    _opacity.dispose();
    super.dispose();
  }

  void _onPeek() {
    if (widget.peek.shown) {
      _opacity.forward();
    } else if (!_opacity.isDismissed) {
      _opacity.reverse();
    } else {
      // Asked to go before it ever showed.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !widget.peek.shown) widget.onHidden();
      });
    }
  }

  void _onStatus(AnimationStatus status) {
    if (status.isDismissed && !widget.peek.shown) widget.onHidden();
  }

  @override
  Widget build(BuildContext context) {
    final page = AppColors.pageBackground;
    return IgnorePointer(
      child: FadeTransition(
        opacity: CurvedAnimation(parent: _opacity, curve: Curves.easeOut),
        child: ShaderMask(
          // Soft at the top and bottom.
          blendMode: BlendMode.dstIn,
          shaderCallback: (bounds) => const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0x00000000),
              Color(0xFF000000),
              Color(0xFF000000),
              Color(0x00000000),
            ],
            stops: [0, 0.06, 0.94, 1],
          ).createShader(bounds),
          child: SizedBox(
            width: RailPeekFade.width,
            height: widget.height(),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: AlignmentDirectional.centerStart,
                  end: AlignmentDirectional.centerEnd,
                  colors: [
                    page.withValues(alpha: 0.96),
                    page.withValues(alpha: 0.9),
                    page.withValues(alpha: 0),
                  ],
                  stops: const [0, 0.6, 1],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
