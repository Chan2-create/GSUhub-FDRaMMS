import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/app_type_scale.dart';
import '../../theme/brand_colors.dart';

/// The administrator's two moments at the door, in one design
/// (2026-12-05): "Login successful" on the sign-in page and "Log out of
/// GSUhub?" in the console. Drawn like the sign-in page itself — the
/// navy-to-gold rule across the top, the GSUhub gear with a small solid
/// pip on it saying what happened, a label over a navy title, and large
/// rounded buttons.
///
/// The same in the light and the dark console: a brand card, white on
/// the dimmed page. Presentation only: what each button does is its
/// caller's.

/// What the pip on the gear says: done, in green; or a question, in navy.
enum BrandModalTone { success, neutral }

class BrandModal extends StatelessWidget {
  const BrandModal({
    required this.tone,
    required this.statusIcon,
    required this.eyebrow,
    required this.title,
    required this.message,
    required this.actions,
    super.key,
    this.body,
  });

  final BrandModalTone tone;

  /// The pip's line icon: [checkIcon], [exitIcon], or another of the
  /// console's Lucide set.
  final String statusIcon;

  /// A word or two in gold capitals over the title: "SIGNED IN".
  final String eyebrow;
  final String title;
  final String message;

  /// Under the message: the account signed in to, say.
  final Widget? body;

  /// The buttons, side by side, each the same width.
  final List<Widget> actions;

  static const double width = 420;

  /// The GSUhub gear, the logo's own cut.
  static const String gearAsset = 'assets/images/gsuhub_gear.png';

  /// Lucide (ISC, `assets/icons/lucide/LICENSE.txt`), as the console's.
  static const String checkIcon = 'assets/icons/lucide/check.svg';
  static const String exitIcon = 'assets/icons/lucide/log-out.svg';

  @override
  Widget build(BuildContext context) {
    final body = this.body;
    final pip = switch (tone) {
      BrandModalTone.success => BrandColors.success,
      BrandModalTone.neutral => BrandColors.navy900,
    };

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(24),
      child: Container(
        width: width,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: BrandColors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: BrandColors.navy950.withValues(alpha: 0.08),
              offset: const Offset(0, 2),
              blurRadius: 6,
            ),
            BoxShadow(
              color: BrandColors.navy950.withValues(alpha: 0.18),
              offset: const Offset(0, 18),
              blurRadius: 44,
            ),
          ],
        ),
        child: Stack(
          children: [
            // A quiet diagonal band, as behind the sign-in form.
            const Positioned.fill(
              child: ExcludeSemantics(
                child: CustomPaint(painter: _BandPainter()),
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  height: 6,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        BrandColors.navy900,
                        BrandColors.navy700,
                        BrandColors.gold500,
                      ],
                      stops: [0, 0.55, 1],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(32, 30, 32, 28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: _GearBadge(icon: statusIcon, pip: pip),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        eyebrow,
                        textAlign: TextAlign.center,
                        style: AppTypeScale.labelSmall.copyWith(
                          color: tone == BrandModalTone.success
                              ? BrandColors.success
                              : BrandColors.gold700,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.4,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Semantics(
                        header: true,
                        child: Text(
                          title,
                          textAlign: TextAlign.center,
                          style: AppTypeScale.headlineSmall.copyWith(
                            color: BrandColors.navy900,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        message,
                        textAlign: TextAlign.center,
                        style: AppTypeScale.bodyMedium.copyWith(
                          color: BrandColors.ink600,
                          height: 1.5,
                        ),
                      ),
                      if (body != null) ...[const SizedBox(height: 20), body],
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          for (final (i, action) in actions.indexed) ...[
                            if (i > 0) const SizedBox(width: 12),
                            Expanded(child: action),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// A focus ring for the keyboard only: a click or a button focused on
  /// opening shows none.
  static bool _keyboardFocused(Set<WidgetState> states) =>
      states.contains(WidgetState.focused) &&
      FocusManager.instance.highlightMode == FocusHighlightMode.traditional;

  /// The card's main button: navy, filled, 52 tall.
  static ButtonStyle primaryStyle() => ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(Size(0, 52)),
    elevation: const WidgetStatePropertyAll(0),
    shape: const WidgetStatePropertyAll(
      RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(14)),
      ),
    ),
    textStyle: WidgetStatePropertyAll(
      AppTypeScale.labelLarge.copyWith(fontWeight: FontWeight.w800),
    ),
    overlayColor: const WidgetStatePropertyAll(Colors.transparent),
    backgroundColor: WidgetStateProperty.resolveWith(
      (states) =>
          states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.pressed)
          ? BrandColors.navy800
          : BrandColors.navy900,
    ),
    foregroundColor: const WidgetStatePropertyAll(BrandColors.white),
    side: WidgetStateProperty.resolveWith(
      (states) => _keyboardFocused(states)
          ? const BorderSide(color: BrandColors.gold500, width: 2)
          : BorderSide.none,
    ),
  );

  /// The card's way back: outlined, the same size.
  static ButtonStyle secondaryStyle() => ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(Size(0, 52)),
    shape: const WidgetStatePropertyAll(
      RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(14)),
      ),
    ),
    textStyle: WidgetStatePropertyAll(
      AppTypeScale.labelLarge.copyWith(fontWeight: FontWeight.w700),
    ),
    overlayColor: const WidgetStatePropertyAll(Colors.transparent),
    foregroundColor: const WidgetStatePropertyAll(BrandColors.ink700),
    backgroundColor: WidgetStateProperty.resolveWith(
      (states) =>
          states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.pressed)
          ? BrandColors.navy50
          : BrandColors.white,
    ),
    side: WidgetStateProperty.resolveWith(
      (states) => BorderSide(
        color: _keyboardFocused(states)
            ? BrandColors.navy800
            : BrandColors.line,
        width: _keyboardFocused(states) ? 2 : 1.2,
      ),
    ),
  );
}

/// The GSUhub gear, with a solid pip on its lower right: a white line
/// icon on [pip], ringed in white so it reads clear of the gear's teeth.
class _GearBadge extends StatelessWidget {
  const _GearBadge({required this.icon, required this.pip});

  final String icon;
  final Color pip;

  static const double _gear = 64;
  static const double _pip = 28;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: _gear + 8,
    height: _gear + 4,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        const Positioned(
          left: 0,
          top: 0,
          width: _gear,
          height: _gear,
          child: Image(
            image: AssetImage(BrandModal.gearAsset),
            fit: BoxFit.contain,
            semanticLabel: 'GSUhub logo',
          ),
        ),
        Positioned(
          right: -2,
          bottom: -2,
          child: ExcludeSemantics(
            child: Container(
              width: _pip,
              height: _pip,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: pip,
                shape: BoxShape.circle,
                border: Border.all(color: BrandColors.white, width: 3),
                boxShadow: [
                  BoxShadow(
                    color: BrandColors.navy950.withValues(alpha: 0.18),
                    offset: const Offset(0, 2),
                    blurRadius: 6,
                  ),
                ],
              ),
              child: SvgPicture.asset(
                icon,
                width: 14,
                height: 14,
                colorFilter: const ColorFilter.mode(
                  BrandColors.white,
                  BlendMode.srcIn,
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _BandPainter extends CustomPainter {
  const _BandPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final band = Path()
      ..moveTo(size.width * 0.72, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height * 0.16)
      ..lineTo(size.width * 0.46, size.height * 0.62)
      ..lineTo(size.width * 0.3, size.height * 0.62)
      ..close();
    canvas.drawPath(
      band,
      Paint()..color = BrandColors.navy50.withValues(alpha: 0.7),
    );
  }

  @override
  bool shouldRepaint(_BandPainter oldDelegate) => false;
}
