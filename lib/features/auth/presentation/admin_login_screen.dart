import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/constants/breakpoints.dart';
import '../../../core/routing/route_paths.dart';
import 'auth_controller.dart';

const double _loginHeaderHeight = 76;
const double _loginCardWidth = 560;
const double _loginCardHeight = 580;
const double _loginFieldHeight = 60;
const double _loginLeftInset = 0.07;
const double _scrollToTopThreshold = 200;

/// The sign-in page's colours, in one place (2026-12-05). The page is
/// always drawn light, so these are fixed rather than theme tokens. The
/// ~70 shades typed by hand before were folded into these: shades that
/// differed by four RGB units or less, which no one can see, became one.
/// The overview's small capitals over each part, and each part's title.
const TextStyle _eyebrowStyle = TextStyle(
  fontFamily: 'Poppins',
  fontSize: 12,
  fontWeight: FontWeight.w700,
  letterSpacing: 1,
  color: _Ink.muted,
);
const TextStyle _sectionTitleStyle = TextStyle(
  fontFamily: 'Poppins',
  fontSize: 25,
  fontWeight: FontWeight.w600,
  color: _Ink.heading,
);

abstract final class _Ink {
  static const Color brand = Color(0xFF2B1A9E);
  static const Color brandDeep = Color(0xFF241597);
  static const Color brandBright = Color(0xFF3C2AB2);
  static const Color violet = Color(0xFF5442C2);
  static const Color violetSoft = Color(0xFF6D5BD0);
  static const Color lavender = Color(0xFF8978DF);
  static const Color lavenderLine = Color(0xFFCBC5F1);
  static const Color lavenderTint = Color(0xFFDFDAFF);
  static const Color tintStrong = Color(0xFFE8E4FF);
  static const Color tint = Color(0xFFECE9FF);
  static const Color tintSoft = Color(0xFFF0EEFA);
  static const Color display = Color(0xFF282832);
  static const Color headingDeep = Color(0xFF17162A);
  static const Color heading = Color(0xFF201D3A);
  static const Color title = Color(0xFF25223D);
  static const Color ink = Color(0xFF35324C);
  static const Color inkSoft = Color(0xFF383744);
  static const Color mockInk = Color(0xFF292837);
  static const Color label = Color(0xFF3B384E);
  static const Color bodyDeep = Color(0xFF565367);
  static const Color bodyStrong = Color(0xFF5F5D70);
  static const Color body = Color(0xFF686579);
  static const Color muted = Color(0xFF77758A);
  static const Color faint = Color(0xFF85829B);
  static const Color fainter = Color(0xFF9896A7);
  static const Color ghost = Color(0xFFA8A8B5);
  static const Color ghostLight = Color(0xFFB8B8C5);
  static const Color fieldBorder = Color(0xFFD8D6E3);
  static const Color lineStrong = Color(0xFFE2DFF0);
  static const Color line = Color(0xFFE7E5F0);
  static const Color lineSoft = Color(0xFFECEAF2);
  static const Color surface = Color(0xFFF8F7FC);
  static const Color amber = Color(0xFFB36A14);
  static const Color rose = Color(0xFFAD4552);
  static const Color overlay = Color(0xBF2A12A3);
  static const Color cardFill = Color(0xEBFFFFFF);
}

/// Admin login: manuscript Figure 13 (§3.5 System Design; Figma node
/// `194:504`).
///
/// Layout, as the figure draws it: white logo bar, full-bleed campus
/// photo under an indigo overlay, university heading block on the left,
/// translucent sign-in card on the right. Since 2026-12-01 the photo is
/// the groupmate's 16:9 picture of the graduates' monument, and on wide
/// monitors the heading and card stay together in the middle, drawn a
/// little larger, rather than drifting to the window's edges.
///
/// There is deliberately no sign-up link — manuscript §1.5 limits access
/// to authorized accounts, and administrators are provisioned rather than
/// self-registered (see docs/firebase_setup.md §3.2).
class AdminLoginScreen extends ConsumerStatefulWidget {
  const AdminLoginScreen({super.key, this.redirectTo});

  /// Where to send the user after a successful sign-in. Set by the route
  /// guard when it intercepts a deep link, so pasting an admin URL while
  /// logged out lands on the intended page rather than the dashboard.
  final String? redirectTo;

  /// The sign-in card, for tests that measure it.
  static const Key cardKey = ValueKey('admin-login-card');

  /// The photograph behind the page (Figure 13's campus photo).
  static const String backgroundPhoto = _CampusBackdrop.photo;

  /// The design scale retained for callers measuring the original layout.
  static double scaleFor(double width) =>
      _AdminLoginScreenState._scaleFor(width);

  @override
  ConsumerState<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends ConsumerState<AdminLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _passwordFocus = FocusNode();
  final _pageScrollController = ScrollController();
  final _systemOverviewKey = GlobalKey();
  bool _obscurePassword = true;
  bool _showScrollToTop = false;

  @override
  void initState() {
    super.initState();
    _pageScrollController.addListener(_handlePageScroll);
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _passwordFocus.dispose();
    _pageScrollController.removeListener(_handlePageScroll);
    _pageScrollController.dispose();
    super.dispose();
  }

  void _handlePageScroll() {
    final shouldShow =
        _pageScrollController.hasClients &&
        _pageScrollController.offset > _scrollToTopThreshold;
    if (!mounted || shouldShow == _showScrollToTop) return;
    setState(() => _showScrollToTop = shouldShow);
  }

  void _scrollToOverview() {
    final overviewContext = _systemOverviewKey.currentContext;
    if (overviewContext == null) return;

    Scrollable.ensureVisible(
      overviewContext,
      alignment: 0.02,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeInOutCubic,
    );
  }

  void _scrollToTop() {
    if (_pageScrollController.hasClients) {
      _pageScrollController.jumpTo(0);
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final router = GoRouter.of(context);
    final navigator = Navigator.of(context, rootNavigator: true);
    final redirectTarget = widget.redirectTo ?? RoutePaths.adminDashboard;
    final successDialog = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _LoginSuccessDialog(),
    );
    final user = await ref
        .read(authControllerProvider.notifier)
        .signIn(
          email: _emailController.text,
          password: _passwordController.text,
        );

    if (user == null) return;

    await navigator.push<void>(successDialog);
    router.go(redirectTarget);
  }

  /// The narrowest window that gets the heading and the card side by
  /// side; narrower, the card stacks under the heading.
  static const double _sideBySideFrom = 1400;

  /// The design scale retained for the existing measurement API.
  static double _scaleFor(double width) =>
      (1 + (width - 1600) / (2844 - 1600) * 0.25).clamp(1.0, 1.25);

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(authControllerProvider);
    final card = _SignInCard(
      key: AdminLoginScreen.cardKey,
      formKey: _formKey,
      emailController: _emailController,
      passwordController: _passwordController,
      passwordFocus: _passwordFocus,
      obscurePassword: _obscurePassword,
      onToggleObscure: () =>
          setState(() => _obscurePassword = !_obscurePassword),
      state: state,
      onSubmit: _submit,
      onForgotPassword: _showPasswordReset,
    );

    return Scaffold(
      backgroundColor: AppColors.sidebarBackground,
      body: Stack(
        fit: StackFit.expand,
        children: [
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                const _LogoBar(),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final isWide =
                          constraints.maxWidth >= _sideBySideFrom &&
                          constraints.maxHeight >= _loginCardHeight + 40;
                      if (isWide) {
                        return SingleChildScrollView(
                          controller: _pageScrollController,
                          child: Column(
                            children: [
                              _DesktopLoginHero(
                                height: constraints.maxHeight,
                                pageWidth: constraints.maxWidth,
                                card: card,
                                onExplore: _scrollToOverview,
                              ),
                              KeyedSubtree(
                                key: _systemOverviewKey,
                                child: const _SystemInformationSection(),
                              ),
                            ],
                          ),
                        );
                      }

                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          const Positioned.fill(child: _CampusBackdrop()),
                          SingleChildScrollView(
                            controller: _pageScrollController,
                            padding: Breakpoints.isCompact(context)
                                ? const EdgeInsets.fromLTRB(16, 40, 16, 24)
                                : const EdgeInsets.fromLTRB(40, 40, 40, 40),
                            child: Column(
                              children: [
                                ConstrainedBox(
                                  constraints: BoxConstraints(
                                    minHeight: (constraints.maxHeight - 80)
                                        .clamp(0.0, double.infinity),
                                  ),
                                  child: Center(
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 561,
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const _HeadingBlock(),
                                          const SizedBox(height: 40),
                                          SizedBox(
                                            width:
                                                (constraints.maxWidth -
                                                        (Breakpoints.isCompact(
                                                              context,
                                                            )
                                                            ? 32
                                                            : 80))
                                                    .clamp(
                                                      0.0,
                                                      _loginCardWidth,
                                                    ),
                                            child: card,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 32),
                                KeyedSubtree(
                                  key: _systemOverviewKey,
                                  child: const _SystemInformationSection(),
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            right: 24,
            bottom: 24,
            child: AnimatedSlide(
              offset: _showScrollToTop ? Offset.zero : const Offset(0, 0.35),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              child: AnimatedOpacity(
                opacity: _showScrollToTop ? 1 : 0,
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 200),
                child: IgnorePointer(
                  ignoring: !_showScrollToTop,
                  child: FloatingActionButton.small(
                    heroTag: 'admin-login-scroll-to-top',
                    tooltip: 'Back to top',
                    onPressed: _scrollToTop,
                    backgroundColor: Colors.white,
                    foregroundColor: _Ink.brand,
                    child: const Icon(Icons.keyboard_double_arrow_up_rounded),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showPasswordReset() async {
    final email = await showDialog<String>(
      context: context,
      builder: (_) => _PasswordResetDialog(initialEmail: _emailController.text),
    );

    if (email == null || !mounted) return;

    await ref.read(authControllerProvider.notifier).sendPasswordReset(email);
  }
}

/// Password-reset prompt, prefilled with whatever is already in the login
/// form's email field.
///
/// It owns its text controller rather than taking one from the caller: a
/// controller disposed the moment `showDialog` returns is still attached to
/// this field while the route animates out, and the field's caret-position
/// callback then runs against a detached render object.
class _PasswordResetDialog extends StatefulWidget {
  const _PasswordResetDialog({required this.initialEmail});

  final String initialEmail;

  @override
  State<_PasswordResetDialog> createState() => _PasswordResetDialogState();
}

class _PasswordResetDialogState extends State<_PasswordResetDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _controller = TextEditingController(text: widget.initialEmail);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: Colors.white,
    surfaceTintColor: Colors.transparent,
    elevation: 18,
    insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: const BorderSide(color: _Ink.line),
    ),
    titlePadding: const EdgeInsets.fromLTRB(28, 28, 28, 12),
    contentPadding: const EdgeInsets.fromLTRB(28, 0, 28, 8),
    actionsPadding: const EdgeInsets.fromLTRB(28, 8, 28, 24),
    actionsAlignment: MainAxisAlignment.end,
    title: Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: _Ink.tint,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(
            Icons.lock_reset_rounded,
            size: 24,
            color: _Ink.brand,
          ),
        ),
        const SizedBox(width: 14),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Reset your password',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: _Ink.title,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'ADMIN ACCOUNT RECOVERY',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: _Ink.brand,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
    content: SizedBox(
      width: 420,
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Enter your GSUhub email address and we will send you a '
              'reset link.',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 13,
                height: 1.6,
                color: _Ink.body,
              ),
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _controller,
              autofocus: true,
              keyboardType: TextInputType.emailAddress,
              style: AppTextStyles.loginFieldValue,
              cursorColor: _Ink.brand,
              decoration: InputDecoration(
                labelText: 'Email',
                hintText: 'you@example.com',
                labelStyle: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 14,
                  color: _Ink.body,
                ),
                hintStyle: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 14,
                  color: _Ink.muted,
                ),
                prefixIcon: const Icon(
                  Icons.mail_outline_rounded,
                  color: _Ink.faint,
                ),
                filled: true,
                fillColor: _Ink.surface,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 18,
                ),
                border: _Field._border(_Ink.fieldBorder),
                enabledBorder: _Field._border(_Ink.fieldBorder),
                focusedBorder: _Field._border(_Ink.brand, width: 1.75),
                errorBorder: _Field._border(AppColors.error),
                focusedErrorBorder: _Field._border(AppColors.error, width: 2),
              ),
              validator: validateEmail,
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        style: TextButton.styleFrom(
          foregroundColor: _Ink.bodyStrong,
          minimumSize: const Size(96, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (_formKey.currentState?.validate() ?? false) {
            Navigator.of(context).pop(_controller.text.trim());
          }
        },
        style: FilledButton.styleFrom(
          backgroundColor: _Ink.brand,
          foregroundColor: Colors.white,
          minimumSize: const Size(140, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: const Text('Send link'),
      ),
    ],
  );
}

/// Shared email validation, also used by the reset dialog.
///
/// The login identifier is an email address, so the field label and
/// validation make that requirement clear.
String? validateEmail(String? value) {
  final email = value?.trim() ?? '';
  if (email.isEmpty) return 'Enter your email address.';
  // Deliberately permissive: the authoritative check is whether Firebase
  // accepts it. This only catches obvious typos before a network round
  // trip.
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
    return 'Enter a valid email address.';
  }
  return null;
}

String? validatePassword(String? value) {
  if (value == null || value.isEmpty) return 'Enter your password.';
  return null;
}

/// The campus photograph under the design's indigo wash (Figure 13).
///
/// The groupmate's photograph of the graduates' monument (2026-12-01), a
/// 16:9 picture with the figures in its middle, so `BoxFit.cover` fills
/// any window without the blurred, faded-edge treatment the old square
/// photograph needed: a wide window loses a little sky and ground, a
/// tall one the sides, and the monument stays whole. It sits a little
/// above centre so the figures, not the rock, are in view. It fades in on
/// load; not under reduced motion.
class _CampusBackdrop extends StatelessWidget {
  const _CampusBackdrop({this.overlay = _Ink.overlay});

  static const String photo = 'assets/images/login_monument.jpg';

  final Color overlay;

  @override
  Widget build(BuildContext context) => _Reveal(
    duration: const Duration(milliseconds: 700),
    child: Stack(
      fit: StackFit.expand,
      children: [
        Transform.scale(
          scale: 1.15,
          alignment: const Alignment(0, 0.4),
          child: const Image(
            image: AssetImage(photo),
            fit: BoxFit.cover,
            alignment: Alignment(0, 0.4),
            semanticLabel: "The graduates' monument on the campus",
          ),
        ),
        // The indigo wash the design lays over the photo so white type
        // stays legible against a busy, sunlit image.
        ColoredBox(color: overlay),
      ],
    ),
  );
}

/// Fades its child in, rising a little, once, when first built: the
/// page's entrance (Chris, 2026-11-15). Declarative, so it needs no
/// timer and settles in tests; and nothing moves when the person has
/// asked their system for reduced motion.
class _Reveal extends StatelessWidget {
  const _Reveal({
    required this.child,
    this.duration = const Duration(milliseconds: 500),
    this.delay = Duration.zero,
    this.rise = 0,
  });

  final Widget child;
  final Duration duration;
  final Duration delay;

  /// How far below its place the child starts, in pixels.
  final double rise;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final total = delay + duration;
    final start = delay.inMilliseconds / total.inMilliseconds;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: total,
      curve: Interval(start, 1, curve: Curves.easeOutCubic),
      child: child,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, rise * (1 - t)),
          child: child,
        ),
      ),
    );
  }
}

/// Empty spacer retained in the form layout.
class _GoldAccent extends StatelessWidget {
  const _GoldAccent();

  @override
  Widget build(BuildContext context) {
    return const SizedBox.shrink();
  }
}

class _LogoBar extends StatelessWidget {
  const _LogoBar();

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: Container(
      height: _loginHeaderHeight,
      width: double.infinity,
      color: AppColors.surface,
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(left: 13),
        child: Row(
          children: [
            SizedBox(
              width: 148,
              height: _loginHeaderHeight,
              child: ClipRect(
                child: OverflowBox(
                  maxWidth: 148,
                  maxHeight: 148,
                  alignment: Alignment.centerLeft,
                  child: Image.asset(
                    'assets/images/gsuhub_logo.png',
                    height: 148,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            const SizedBox(
              width: 1,
              height: 34,
              child: ColoredBox(color: _Ink.line),
            ),
            const SizedBox(width: 14),
            const Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'A SERVICE OF',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 9,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.1,
                      color: _Ink.muted,
                    ),
                  ),
                  SizedBox(height: 3),
                  Text(
                    'GENERAL SERVICES UNIT',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.3,
                      height: 1.2,
                      color: _Ink.brand,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// "Login successful" (19dab1f), then the console (2026-12-05): it moves
/// on by itself after [_pause], so signing in needs no second click;
/// Continue moves on at once.
class _LoginSuccessDialog extends StatefulWidget {
  const _LoginSuccessDialog();

  @override
  State<_LoginSuccessDialog> createState() => _LoginSuccessDialogState();
}

class _LoginSuccessDialogState extends State<_LoginSuccessDialog> {
  static const Duration _pause = Duration(milliseconds: 1200);
  Timer? _timer;
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(_pause, _close);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _close() {
    if (_closed || !mounted) return;
    _closed = true;
    _timer?.cancel();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Colors.transparent,
    insetPadding: const EdgeInsets.all(24),
    child: Container(
      width: 420,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _Ink.line),
        boxShadow: const [
          BoxShadow(
            color: Color(0x330B1238),
            offset: Offset(0, 18),
            blurRadius: 42,
            spreadRadius: -10,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(
              color: _Ink.tint,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.check_rounded, color: _Ink.brand, size: 34),
          ),
          const SizedBox(height: 20),
          const Text(
            'Login successful',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 22,
              fontWeight: FontWeight.w600,
              color: _Ink.title,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            "You're signed in to the GSUhub admin portal.",
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 14,
              height: 1.6,
              color: _Ink.body,
            ),
          ),
          const SizedBox(height: 28),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton(
              onPressed: _close,
              style: FilledButton.styleFrom(
                backgroundColor: _Ink.brand,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Continue',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _MockupBrandMark extends StatelessWidget {
  const _MockupBrandMark({required this.width, required this.height});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    height: height,
    child: ClipRect(
      child: OverflowBox(
        maxWidth: width,
        maxHeight: width,
        child: Image.asset(
          'assets/images/gsuhub_logo.png',
          width: width,
          height: width,
          semanticLabel: 'GSUhub logo',
        ),
      ),
    ),
  );
}

class _HeadingBlock extends StatelessWidget {
  const _HeadingBlock();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      // Scaled down, never broken mid-word, where the window is narrower
      // than the design's two lines.
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          'DAVAO ORIENTAL STATE\nUNIVERSITY',
          style: AppTextStyles.loginHeadline.copyWith(
            fontSize: 56,
            height: 1.1,
          ),
        ),
      ),
      const SizedBox(height: 24),
      SizedBox(
        width: 434,
        child: Text(
          'GSUhub  Facility Damage Reporting and Maintenance '
          'Management System',
          style: AppTextStyles.loginSubtitle,
        ),
      ),
      const SizedBox(height: 16),
      Text(
        'Excellence, Innovation, and Inclusion in Higher Education.',
        style: AppTextStyles.loginTagline,
      ),
      const SizedBox(height: 24),
      const Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          _FeaturePill(
            icon: Icons.fact_check_outlined,
            label: 'Facility reports',
          ),
          _FeaturePill(icon: Icons.handyman_outlined, label: 'Work orders'),
          _FeaturePill(
            icon: Icons.update_outlined,
            label: 'Maintenance updates',
          ),
        ],
      ),
    ],
  );
}

class _FeaturePill extends StatefulWidget {
  const _FeaturePill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  State<_FeaturePill> createState() => _FeaturePillState();
}

class _FeaturePillState extends State<_FeaturePill> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 160);

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedSlide(
        offset: Offset(0, _isHovered ? -0.06 : 0),
        duration: duration,
        curve: Curves.easeOutCubic,
        child: AnimatedContainer(
          duration: duration,
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: _isHovered
                ? const Color(0x35FFFFFF)
                : const Color(0x20FFFFFF),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: _isHovered
                  ? const Color(0x70FFFFFF)
                  : const Color(0x42FFFFFF),
            ),
            boxShadow: _isHovered
                ? const [
                    BoxShadow(
                      color: Color(0x1FFFFFFF),
                      blurRadius: 12,
                      spreadRadius: 1,
                    ),
                  ]
                : const [],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(widget.icon, size: 16, color: Colors.white),
              const SizedBox(width: 7),
              Text(
                widget.label,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DesktopLoginHero extends StatelessWidget {
  const _DesktopLoginHero({
    required this.height,
    required this.pageWidth,
    required this.card,
    required this.onExplore,
  });

  final double height;
  final double pageWidth;
  final Widget card;
  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: pageWidth >= 1500 ? 60 : 57,
          child: Stack(
            fit: StackFit.expand,
            children: [
              const _CampusBackdrop(overlay: Color(0x552A12A3)),
              const ColoredBox(color: Color(0xCCFFFFFF)),
              Stack(
                children: [
                  Positioned.fill(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        pageWidth * _loginLeftInset,
                        32,
                        20,
                        76,
                      ),
                      child: _Reveal(
                        delay: const Duration(milliseconds: 100),
                        rise: 12,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Row(
                            children: [
                              Expanded(
                                flex: pageWidth >= 1500 ? 60 : 56,
                                child: const _DesktopHeroCopy(),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                flex: pageWidth >= 1500 ? 40 : 44,
                                child: const _HeroDashboardMockup(),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 44,
                    child: Center(
                      child: Material(
                        color: Colors.white,
                        shape: const StadiumBorder(
                          side: BorderSide(color: _Ink.lineStrong),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: onExplore,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 44),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 10,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.keyboard_double_arrow_down,
                                    size: 18,
                                    color: _Ink.brand,
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    'EXPLORE THE SYSTEM',
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.8,
                                      color: _Ink.bodyStrong,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const Positioned(
                    left: 0,
                    right: 0,
                    bottom: 12,
                    child: Center(
                      child: Text(
                        'GSUhub  •  Davao Oriental State University',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          fontWeight: FontWeight.w400,
                          color: _Ink.bodyStrong,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          flex: pageWidth >= 1500 ? 40 : 43,
          child: Container(
            decoration: const BoxDecoration(
              color: _Ink.surface,
              border: Border(left: BorderSide(color: _Ink.line)),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Center(
                child: SizedBox(width: _loginCardWidth, child: card),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _DesktopHeroCopy extends StatelessWidget {
  const _DesktopHeroCopy();

  @override
  Widget build(BuildContext context) => const Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'CAMPUS FACILITIES, CONNECTED',
        style: TextStyle(
          fontFamily: 'Poppins',
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.1,
          color: _Ink.brand,
        ),
      ),
      SizedBox(height: 16),
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          'DAVAO ORIENTAL STATE\nUNIVERSITY',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 58,
            height: 1.05,
            fontWeight: FontWeight.w800,
            color: _Ink.display,
          ),
        ),
      ),
      SizedBox(height: 20),
      Text.rich(
        TextSpan(
          children: [
            TextSpan(text: 'Facility care, '),
            TextSpan(
              text: 'made clearer.',
              style: TextStyle(color: _Ink.brand),
            ),
          ],
        ),
        style: TextStyle(
          fontFamily: 'Poppins',
          fontSize: 21,
          fontWeight: FontWeight.w600,
          color: _Ink.inkSoft,
        ),
      ),
      SizedBox(height: 10),
      Text(
        'GSUhub connects facility reports, maintenance work, and progress '
        'tracking in one campus workspace.',
        style: TextStyle(
          fontFamily: 'Poppins',
          fontSize: 16,
          height: 1.65,
          color: _Ink.bodyDeep,
        ),
      ),
      SizedBox(height: 10),
      Text(
        'Excellence, Innovation, and Inclusion in Higher Education.',
        style: TextStyle(
          fontFamily: 'Poppins',
          fontSize: 15,
          height: 1.5,
          color: _Ink.body,
        ),
      ),
      SizedBox(height: 18),
      Wrap(
        spacing: 7,
        runSpacing: 7,
        children: [
          _DesktopFeatureTag(
            icon: Icons.fact_check_outlined,
            label: 'Facility reports',
          ),
          _DesktopFeatureTag(
            icon: Icons.handyman_outlined,
            label: 'Work orders',
          ),
          _DesktopFeatureTag(
            icon: Icons.update_outlined,
            label: 'Maintenance updates',
          ),
        ],
      ),
    ],
  );
}

class _DesktopFeatureTag extends StatelessWidget {
  const _DesktopFeatureTag({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
    decoration: BoxDecoration(
      color: _Ink.tintSoft,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: _Ink.line),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: _Ink.brand),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: _Ink.bodyDeep,
          ),
        ),
      ],
    ),
  );
}

class _HeroDashboardMockup extends StatelessWidget {
  const _HeroDashboardMockup();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      final screenHeight = (width * 0.65).clamp(185.0, 225.0);

      return SizedBox(
        height: 350,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              right: 0,
              top: 32,
              left: width * 0.11,
              child: Container(
                height: screenHeight,
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: _Ink.mockInk,
                  borderRadius: BorderRadius.circular(13),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x1C292837),
                      blurRadius: 22,
                      offset: Offset(0, 12),
                    ),
                  ],
                ),
                child: const ClipRRect(
                  borderRadius: BorderRadius.all(Radius.circular(8)),
                  child: _HeroDashboardScreen(),
                ),
              ),
            ),
            Positioned(
              left: width * 0.15,
              right: width * 0.01,
              top: 36 + screenHeight,
              child: Container(
                height: 18,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [_Ink.fieldBorder, _Ink.ghostLight],
                  ),
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(9),
                  ),
                  border: Border.all(color: _Ink.ghost),
                ),
              ),
            ),
            Positioned(
              left: 0,
              top: 135,
              child: Container(
                width: width * 0.3,
                height: 185,
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: _Ink.mockInk,
                  borderRadius: BorderRadius.circular(15),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x1C292837),
                      blurRadius: 18,
                      offset: Offset(0, 9),
                    ),
                  ],
                ),
                child: const ClipRRect(
                  borderRadius: BorderRadius.all(Radius.circular(11)),
                  child: _HeroPhoneScreen(),
                ),
              ),
            ),
            Positioned(
              top: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _Ink.line),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x101D164A),
                      blurRadius: 12,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: const Text(
                  'ILLUSTRATIVE PREVIEW · NOT LIVE',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                    color: _Ink.brand,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _HeroDashboardScreen extends StatelessWidget {
  const _HeroDashboardScreen();

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Colors.white,
    child: Column(
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          child: Row(
            children: [
              _MockupBrandMark(width: 48, height: 16),
              Spacer(),
              Icon(
                Icons.notifications_none_rounded,
                size: 11,
                color: _Ink.muted,
              ),
              SizedBox(width: 6),
              Icon(Icons.account_circle_outlined, size: 11, color: _Ink.muted),
            ],
          ),
        ),
        Expanded(
          child: Row(
            children: [
              Container(
                width: 26,
                color: _Ink.surface,
                child: const Column(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    Icon(Icons.dashboard_outlined, size: 11, color: _Ink.brand),
                    Icon(
                      Icons.assignment_outlined,
                      size: 11,
                      color: _Ink.fainter,
                    ),
                    Icon(
                      Icons.handyman_outlined,
                      size: 11,
                      color: _Ink.fainter,
                    ),
                    Icon(
                      Icons.insights_outlined,
                      size: 11,
                      color: _Ink.fainter,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(7),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Dashboard',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          color: _Ink.title,
                        ),
                      ),
                      const SizedBox(height: 5),
                      const Row(
                        children: [
                          Expanded(
                            child: _HeroDashboardMetric(label: 'Reports'),
                          ),
                          SizedBox(width: 4),
                          Expanded(
                            child: _HeroDashboardMetric(label: 'Work orders'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Expanded(
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: _Ink.surface,
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(color: _Ink.lineSoft),
                          ),
                          child: const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Maintenance activity',
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 6,
                                  fontWeight: FontWeight.w600,
                                  color: _Ink.body,
                                ),
                              ),
                              SizedBox(height: 3),
                              Expanded(
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceEvenly,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    _HeroChartBar(height: 15),
                                    _HeroChartBar(height: 25),
                                    _HeroChartBar(height: 19),
                                    _HeroChartBar(height: 34),
                                    _HeroChartBar(height: 28),
                                    _HeroChartBar(height: 42),
                                    _HeroChartBar(height: 23),
                                    _HeroChartBar(height: 36),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _HeroDashboardMetric extends StatelessWidget {
  const _HeroDashboardMetric({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: _Ink.surface,
      borderRadius: BorderRadius.circular(4),
      border: Border.all(color: _Ink.lineSoft),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 6,
            color: _Ink.muted,
          ),
        ),
        const Text(
          '—',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 10,
            height: 1,
            fontWeight: FontWeight.w700,
            color: _Ink.brand,
          ),
        ),
      ],
    ),
  );
}

class _HeroChartBar extends StatelessWidget {
  const _HeroChartBar({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) => Container(
    width: 7,
    height: height,
    decoration: BoxDecoration(
      color: _Ink.lavender,
      borderRadius: BorderRadius.circular(3),
    ),
  );
}

class _HeroPhoneScreen extends StatelessWidget {
  const _HeroPhoneScreen();

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Colors.white,
    child: Column(
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(5, 6, 5, 4),
          child: Row(
            children: [
              _MockupBrandMark(width: 28, height: 10),
              Spacer(),
              Icon(Icons.menu_rounded, size: 9, color: _Ink.muted),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Campus updates',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 6,
                    fontWeight: FontWeight.w600,
                    color: _Ink.title,
                  ),
                ),
                const SizedBox(height: 4),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: Semantics(
                      image: true,
                      label: 'Campus dashboard preview',
                      child: const DecoratedBox(
                        decoration: BoxDecoration(
                          image: DecorationImage(
                            image: AssetImage(_CampusBackdrop.photo),
                            fit: BoxFit.cover,
                            alignment: Alignment(0, 0.4),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _Ink.tintSoft,
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.assignment_turned_in_outlined,
                        size: 8,
                        color: _Ink.brand,
                      ),
                      SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          'Facility reports',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 5,
                            fontWeight: FontWeight.w600,
                            color: _Ink.bodyDeep,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 5),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class _SystemInformationSection extends StatelessWidget {
  const _SystemInformationSection();

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    color: _Ink.surface,
    padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 80),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
              decoration: BoxDecoration(
                color: _Ink.tint,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.dashboard_customize_outlined,
                    size: 16,
                    color: _Ink.brand,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'THE GSUHUB ADMIN SYSTEM',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1,
                      color: _Ink.brand,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            const Text(
              'One connected system for campus facility care.',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 36,
                height: 1.18,
                fontWeight: FontWeight.w700,
                color: _Ink.heading,
              ),
            ),
            const SizedBox(height: 14),
            const SizedBox(
              width: 820,
              child: Text(
                'GSUhub brings facility reports, maintenance coordination, '
                'people, equipment and operational insights into one '
                'administrator workspace. Follow an issue from its first '
                'report through review, assignment and resolution.',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 16,
                  height: 1.75,
                  color: _Ink.body,
                ),
              ),
            ),
            const SizedBox(height: 46),
            const Text(
              'A CLEAR PATH FROM ISSUE TO RESOLUTION',
              style: _eyebrowStyle,
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: _Ink.line),
              ),
              child: const Wrap(
                spacing: 14,
                runSpacing: 14,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  _WorkflowStep(
                    number: '01',
                    title: 'Report',
                    icon: Icons.add_a_photo_outlined,
                  ),
                  _WorkflowStep(
                    number: '02',
                    title: 'Review',
                    icon: Icons.fact_check_outlined,
                  ),
                  _WorkflowStep(
                    number: '03',
                    title: 'Assign',
                    icon: Icons.assignment_ind_outlined,
                  ),
                  _WorkflowStep(
                    number: '04',
                    title: 'Resolve',
                    icon: Icons.task_alt_rounded,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 42),
            const _DashboardPreview(),
            const SizedBox(height: 54),
            const Text(
              'TOOLS FOR EVERY STAGE OF THE WORK',
              style: _eyebrowStyle,
            ),
            const SizedBox(height: 12),
            const Text(
              'A practical view of campus operations.',
              style: _sectionTitleStyle,
            ),
            const SizedBox(height: 24),
            const _CardGrid(
              floor: 260.0,
              narrowFloor: 280.0,
              cards: [
                _CapabilityCard(
                  icon: Icons.fact_check_outlined,
                  title: 'Damage reports & review',
                  description:
                      'Review reported issues alongside their location, '
                      'description, damage type and priority. Assess '
                      'submissions and keep report status and follow-up '
                      'visible to the admin team.',
                ),
                _CapabilityCard(
                  icon: Icons.handyman_outlined,
                  title: 'Work orders & assignments',
                  description:
                      'Coordinate maintenance work from a shared queue. '
                      'Assign personnel, set priorities and target dates, '
                      'then track work through its progress and '
                      'completion.',
                ),
                _CapabilityCard(
                  icon: Icons.apartment_outlined,
                  title: 'Facilities & equipment',
                  description:
                      'Organize campus buildings, rooms and equipment '
                      'in one directory. Keep service activity connected '
                      'to the place or asset that needs attention.',
                ),
                _CapabilityCard(
                  icon: Icons.groups_2_outlined,
                  title: 'Personnel & user accounts',
                  description:
                      'Maintain personnel and account records, review '
                      'availability and assignments, and support '
                      'role-appropriate access for the people who use '
                      'the system.',
                ),
                _CapabilityCard(
                  icon: Icons.inventory_2_outlined,
                  title: 'Inventory & tools',
                  description:
                      'Keep track of materials, stock levels, tool loans, '
                      'repairs and requests so administrators can see '
                      'what is available and what may need attention.',
                ),
                _CapabilityCard(
                  icon: Icons.insights_outlined,
                  title: 'Insights & accountability',
                  description:
                      'Review operational trends such as report volume, '
                      'resolution time and completion. Notifications and '
                      'the audit log help administrators stay informed '
                      'and review recorded actions.',
                ),
              ],
            ),
            const SizedBox(height: 54),
            const Text(
              'BUILT FOR THE PEOPLE BEHIND CAMPUS CARE',
              style: _eyebrowStyle,
            ),
            const SizedBox(height: 12),
            const Text(
              'One workspace, clear responsibilities.',
              style: _sectionTitleStyle,
            ),
            const SizedBox(height: 24),
            const _CardGrid(
              floor: 220.0,
              narrowFloor: 240.0,
              cards: [
                _CapabilityCard(
                  icon: Icons.admin_panel_settings_outlined,
                  title: 'Administrators',
                  description:
                      'Review facility reports, prioritize issues, '
                      'coordinate assignments and monitor the work '
                      'moving across campus.',
                ),
                _CapabilityCard(
                  icon: Icons.engineering_outlined,
                  title: 'Maintenance personnel',
                  description:
                      'Receive assigned work, update progress and '
                      'coordinate materials or tools needed to complete '
                      'service tasks.',
                ),
                _CapabilityCard(
                  icon: Icons.campaign_outlined,
                  title: 'Reporters',
                  description:
                      'Submit facility damage details and follow the '
                      'progress of issues reported to the university.',
                ),
              ],
            ),
            const SizedBox(height: 42),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: _Ink.brandDeep,
                borderRadius: BorderRadius.circular(18),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x1F241597),
                    blurRadius: 24,
                    offset: Offset(0, 10),
                  ),
                ],
              ),
              child: const Row(
                children: [
                  Icon(Icons.school_outlined, size: 30, color: Colors.white),
                  SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Supporting a better-maintained campus',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'A shared operational picture helps teams coordinate '
                          'responsibilities, respond to facility needs and '
                          'follow work to completion.',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 14,
                            height: 1.6,
                            color: Color(0xDFFFFFFF),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 30),
            const Center(
              child: Text(
                'Need administrator access? Contact your GSU administrator.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13,
                  color: _Ink.muted,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _DashboardPreview extends StatelessWidget {
  const _DashboardPreview();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(
        spacing: 16,
        runSpacing: 12,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'A quick look inside the admin dashboard.',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 24,
                  fontWeight: FontWeight.w600,
                  color: _Ink.heading,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'One place to review reports and monitor maintenance work.',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 14,
                  color: _Ink.body,
                ),
              ),
            ],
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: _Ink.tint,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text(
              'ILLUSTRATIVE PREVIEW · NOT LIVE DATA',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                color: _Ink.brand,
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 20),
      LayoutBuilder(
        builder: (context, constraints) {
          final showSidebar = constraints.maxWidth >= 760;
          return Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: _Ink.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _Ink.lineStrong),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x101D164A),
                  blurRadius: 24,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (showSidebar) const _DashboardPreviewSidebar(),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.all(showSidebar ? 22 : 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Dashboard',
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 20,
                                      fontWeight: FontWeight.w600,
                                      color: _Ink.title,
                                    ),
                                  ),
                                  SizedBox(height: 3),
                                  Text(
                                    'Campus maintenance overview',
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 12,
                                      color: _Ink.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.notifications_none_rounded,
                              color: _Ink.muted,
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final columns = constraints.maxWidth >= 680
                                ? 3
                                : constraints.maxWidth >= 390
                                ? 2
                                : 1;
                            const gap = 10.0;
                            final width =
                                (constraints.maxWidth - gap * (columns - 1)) /
                                columns;

                            return Wrap(
                              spacing: gap,
                              runSpacing: gap,
                              children: [
                                SizedBox(
                                  width: width,
                                  child: const _DashboardPreviewStat(
                                    label: 'Total reports',
                                    icon: Icons.assignment_outlined,
                                    color: _Ink.violet,
                                  ),
                                ),
                                SizedBox(
                                  width: width,
                                  child: const _DashboardPreviewStat(
                                    label: 'Needs review',
                                    icon: Icons.rate_review_outlined,
                                    color: _Ink.amber,
                                  ),
                                ),
                                SizedBox(
                                  width: width,
                                  child: const _DashboardPreviewStat(
                                    label: 'Stuck reports',
                                    icon: Icons.hourglass_bottom_rounded,
                                    color: _Ink.rose,
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 14),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final columns = constraints.maxWidth >= 620 ? 2 : 1;
                            const gap = 12.0;
                            final width =
                                (constraints.maxWidth - gap * (columns - 1)) /
                                columns;

                            return Wrap(
                              spacing: gap,
                              runSpacing: gap,
                              children: [
                                SizedBox(
                                  width: width,
                                  child: const _DashboardPreviewChart(
                                    title: 'Reports by status',
                                    icon: Icons.donut_small_outlined,
                                  ),
                                ),
                                SizedBox(
                                  width: width,
                                  child: const _DashboardPreviewChart(
                                    title: 'Resolution trend',
                                    icon: Icons.trending_up_rounded,
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    ],
  );
}

class _DashboardPreviewSidebar extends StatelessWidget {
  const _DashboardPreviewSidebar();

  @override
  Widget build(BuildContext context) => Container(
    width: 158,
    padding: const EdgeInsets.fromLTRB(12, 18, 12, 18),
    decoration: const BoxDecoration(
      color: _Ink.surface,
      border: Border(right: BorderSide(color: _Ink.line)),
    ),
    child: const Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [_MockupBrandMark(width: 96, height: 31)]),
        SizedBox(height: 26),
        _DashboardPreviewNavItem(
          icon: Icons.dashboard_outlined,
          label: 'Dashboard',
          selected: true,
        ),
        _DashboardPreviewNavItem(
          icon: Icons.assignment_outlined,
          label: 'Damage reports',
        ),
        _DashboardPreviewNavItem(
          icon: Icons.handyman_outlined,
          label: 'Work orders',
        ),
        _DashboardPreviewNavItem(
          icon: Icons.apartment_outlined,
          label: 'Facilities',
        ),
        _DashboardPreviewNavItem(
          icon: Icons.insights_outlined,
          label: 'Analytics',
        ),
      ],
    ),
  );
}

class _DashboardPreviewNavItem extends StatelessWidget {
  const _DashboardPreviewNavItem({
    required this.icon,
    required this.label,
    this.selected = false,
  });

  final IconData icon;
  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 7),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
    decoration: BoxDecoration(
      color: selected ? _Ink.tintStrong : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      children: [
        Icon(icon, size: 15, color: selected ? _Ink.brand : _Ink.muted),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 10,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              color: selected ? _Ink.brand : _Ink.body,
            ),
          ),
        ),
      ],
    ),
  );
}

class _DashboardPreviewStat extends StatelessWidget {
  const _DashboardPreviewStat({
    required this.label,
    required this.icon,
    required this.color,
  });

  final String label;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 76),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(11),
      border: Border.all(color: _Ink.line),
    ),
    child: Row(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, size: 16, color: color),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 10,
                  color: _Ink.muted,
                ),
              ),
              const Text(
                '—',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 20,
                  height: 1.15,
                  fontWeight: FontWeight.w600,
                  color: _Ink.title,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _DashboardPreviewChart extends StatelessWidget {
  const _DashboardPreviewChart({required this.title, required this.icon});

  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    height: 126,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(11),
      border: Border.all(color: _Ink.line),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 15, color: _Ink.brand),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: _Ink.ink,
                ),
              ),
            ),
            const Icon(Icons.more_horiz, size: 18, color: _Ink.fainter),
          ],
        ),
        const SizedBox(height: 12),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (final height in const [24.0, 38.0, 30.0, 48.0, 35.0])
                Container(
                  width: 18,
                  height: height,
                  decoration: BoxDecoration(
                    color: _Ink.violetSoft.withValues(alpha: 0.18),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(5),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _WorkflowStep extends StatelessWidget {
  const _WorkflowStep({
    required this.number,
    required this.title,
    required this.icon,
  });

  final String number;
  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: _Ink.tint,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Icon(icon, size: 19, color: _Ink.brand),
      ),
      const SizedBox(width: 10),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'STEP $number',
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: _Ink.faint,
            ),
          ),
          Text(
            title,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: _Ink.title,
            ),
          ),
        ],
      ),
    ],
  );
}

/// The overview's cards three, two or one to a row, as the width allows
/// (2026-12-05: one grid in place of two hand-written copies). Each card
/// is at least [floor] tall — [narrowFloor] below 900 wide — and grows
/// when its text needs more, instead of overflowing.
class _CardGrid extends StatelessWidget {
  const _CardGrid({
    required this.cards,
    required this.floor,
    required this.narrowFloor,
  });

  final List<Widget> cards;
  final double floor;
  final double narrowFloor;

  static const double _gap = 18;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      final columns = width >= 900
          ? 3
          : width >= 600
          ? 2
          : 1;
      final cardWidth = (width - _gap * (columns - 1)) / columns;
      return Wrap(
        spacing: _gap,
        runSpacing: _gap,
        children: [
          for (final card in cards)
            ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: width >= 900 ? floor : narrowFloor,
                minWidth: cardWidth,
                maxWidth: cardWidth,
              ),
              child: card,
            ),
        ],
      );
    },
  );
}

class _CapabilityCard extends StatefulWidget {
  const _CapabilityCard({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  State<_CapabilityCard> createState() => _CapabilityCardState();
}

class _CapabilityCardState extends State<_CapabilityCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedSlide(
        offset: Offset(0, _isHovered ? -0.025 : 0),
        duration: duration,
        curve: Curves.easeOutCubic,
        child: AnimatedContainer(
          duration: duration,
          curve: Curves.easeOutCubic,
          constraints: const BoxConstraints(minHeight: 220),
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _isHovered ? _Ink.lavenderLine : _Ink.line,
            ),
            boxShadow: [
              BoxShadow(
                color: _isHovered
                    ? const Color(0x1F241597)
                    : const Color(0x0D1D164A),
                blurRadius: _isHovered ? 26 : 18,
                offset: Offset(0, _isHovered ? 12 : 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AnimatedContainer(
                duration: duration,
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: _isHovered ? _Ink.lavenderTint : _Ink.tint,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(widget.icon, size: 22, color: _Ink.brand),
              ),
              const SizedBox(height: 18),
              Text(
                widget.title,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: _Ink.title,
                ),
              ),
              const SizedBox(height: 9),
              Text(
                widget.description,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13,
                  height: 1.65,
                  color: _Ink.body,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SignInCard extends StatelessWidget {
  const _SignInCard({
    required this.formKey,
    required this.emailController,
    required this.passwordController,
    required this.passwordFocus,
    required this.obscurePassword,
    required this.onToggleObscure,
    required this.state,
    required this.onSubmit,
    required this.onForgotPassword,
    super.key,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final FocusNode passwordFocus;
  final bool obscurePassword;
  final VoidCallback onToggleObscure;
  final LoginState state;
  final Future<void> Function() onSubmit;
  final Future<void> Function() onForgotPassword;

  @override
  Widget build(BuildContext context) => _Reveal(
    delay: const Duration(milliseconds: 150),
    rise: 16,
    child: Container(
      constraints: const BoxConstraints(minHeight: _loginCardHeight),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: _Ink.cardFill,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xBFFFFFFF)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x360B1238),
            offset: Offset(0, 18),
            blurRadius: 42,
            spreadRadius: -10,
          ),
        ],
      ),
      child: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const _GoldAccent(),
            Padding(
              padding: Breakpoints.isCompact(context)
                  ? const EdgeInsets.fromLTRB(24, 32, 24, 28)
                  : const EdgeInsets.fromLTRB(56, 40, 56, 36),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: _Ink.tint,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.admin_panel_settings_outlined,
                          color: _Ink.brand,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ADMIN PORTAL',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.1,
                              color: _Ink.brand,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Secure administrator access',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 12,
                              color: _Ink.muted,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'Welcome back!',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 26,
                      fontWeight: FontWeight.w600,
                      height: 1.2,
                      color: _Ink.headingDeep,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Sign in to continue to your dashboard.',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 14,
                      color: _Ink.muted,
                    ),
                  ),
                  const SizedBox(height: 22),
                  if (state.errorMessage != null) ...[
                    _Banner(
                      message: state.errorMessage!,
                      background: AppColors.statusPendingBackground,
                      foreground: AppColors.statusPendingForeground,
                      icon: Icons.error_outline,
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (state.sessionNotice != null) ...[
                    _Banner(
                      message: state.sessionNotice!,
                      background: AppColors.statusNeutralBackground,
                      foreground: AppColors.statusNeutralForeground,
                      icon: Icons.timer_off_outlined,
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (state.infoMessage != null) ...[
                    _Banner(
                      message: state.infoMessage!,
                      background: AppColors.statusResolvedBackground,
                      foreground: AppColors.statusResolvedForeground,
                      icon: Icons.mark_email_read_outlined,
                    ),
                    const SizedBox(height: 16),
                  ],
                  const Text(
                    'EMAIL',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.7,
                      color: _Ink.label,
                    ),
                  ),
                  const SizedBox(height: 7),
                  _Field(
                    controller: emailController,
                    hint: 'Email',
                    prefixIcon: Icons.email_outlined,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.username],
                    validator: validateEmail,
                    enabled: !state.isSubmitting,
                    textInputAction: TextInputAction.next,
                    onSubmitted: (_) => passwordFocus.requestFocus(),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'PASSWORD',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.7,
                      color: _Ink.label,
                    ),
                  ),
                  const SizedBox(height: 7),
                  _Field(
                    controller: passwordController,
                    focusNode: passwordFocus,
                    hint: 'Password',
                    prefixIcon: Icons.lock_outline_rounded,
                    obscureText: obscurePassword,
                    autofillHints: const [AutofillHints.password],
                    validator: validatePassword,
                    enabled: !state.isSubmitting,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => onSubmit(),
                    suffix: IconButton(
                      onPressed: onToggleObscure,
                      color: _Ink.muted,
                      icon: Icon(
                        obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 20,
                      ),
                      tooltip: obscurePassword
                          ? 'Show password'
                          : 'Hide password',
                    ),
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    height: 50,
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: state.isSubmitting ? null : onSubmit,
                      style:
                          FilledButton.styleFrom(
                            backgroundColor: _Ink.brand,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            elevation: 0,
                            animationDuration: const Duration(
                              milliseconds: 150,
                            ),
                          ).copyWith(
                            backgroundColor: WidgetStateProperty.resolveWith(
                              (states) => states.contains(WidgetState.hovered)
                                  ? _Ink.brandBright
                                  : _Ink.brand,
                            ),
                            elevation: WidgetStateProperty.resolveWith(
                              (states) =>
                                  states.contains(WidgetState.hovered) &&
                                      !states.contains(WidgetState.pressed)
                                  ? 4
                                  : 0,
                            ),
                            shadowColor: const WidgetStatePropertyAll(
                              Color(0x442B1A9E),
                            ),
                          ),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 150),
                        child: state.isSubmitting
                            ? const SizedBox(
                                key: ValueKey('busy'),
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.textOnDark,
                                ),
                              )
                            : const Text(
                                'LOGIN',
                                key: ValueKey('label'),
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.4,
                                  color: AppColors.textOnDark,
                                ),
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 24,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: state.isSubmitting ? null : onForgotPassword,
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const Text(
                          'Forget password?',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 14,
                            fontWeight: FontWeight.w400,
                            color: _Ink.brand,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: _Ink.tintSoft,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _Ink.line),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.shield_outlined,
                          size: 20,
                          color: _Ink.brand,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Authorized access only',
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: _Ink.ink,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Need access? Contact your GSU administrator.',
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 11,
                                  color: _Ink.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.hint,
    required this.validator,
    required this.enabled,
    this.focusNode,
    this.obscureText = false,
    this.keyboardType,
    this.autofillHints,
    this.textInputAction,
    this.onSubmitted,
    this.prefixIcon,
    this.suffix,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final String hint;
  final bool obscureText;
  final TextInputType? keyboardType;
  final Iterable<String>? autofillHints;
  final TextInputAction? textInputAction;
  final void Function(String)? onSubmitted;
  final IconData? prefixIcon;
  final Widget? suffix;
  final String? Function(String?) validator;
  final bool enabled;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    focusNode: focusNode,
    obscureText: obscureText,
    keyboardType: keyboardType,
    autofillHints: autofillHints,
    textInputAction: textInputAction,
    onFieldSubmitted: onSubmitted,
    validator: validator,
    enabled: enabled,
    style: AppTextStyles.loginFieldValue,
    decoration: InputDecoration(
      hintText: hint,
      hintStyle: AppTextStyles.loginFieldPlaceholder.copyWith(
        fontSize: 16,
        color: _Ink.muted,
      ),
      filled: true,
      isDense: true,
      fillColor: _Ink.surface,
      constraints: const BoxConstraints(minHeight: _loginFieldHeight),
      // A faint indigo under the pointer; the border's own change to the
      // focused colour is animated by the field itself.
      hoverColor: const Color(0x0A2B1A9E),
      prefixIcon: prefixIcon == null
          ? null
          : Icon(prefixIcon, color: _Ink.faint, size: 22),
      prefixIconConstraints: const BoxConstraints(minWidth: 52),
      suffixIcon: suffix,
      suffixIconConstraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: _border(_Ink.fieldBorder),
      enabledBorder: _border(_Ink.fieldBorder),
      focusedBorder: _border(_Ink.brand, width: 1.75),
      errorBorder: _border(AppColors.error),
      focusedErrorBorder: _border(AppColors.error, width: 2),
    ),
  );

  static OutlineInputBorder _border(Color color, {double width = 1}) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: color, width: width),
      );
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.message,
    required this.background,
    required this.foreground,
    required this.icon,
  });

  final String message;
  final Color background;
  final Color foreground;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(4),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: foreground),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            message,
            style: AppTextStyles.bodySmall.copyWith(color: foreground),
          ),
        ),
      ],
    ),
  );
}
