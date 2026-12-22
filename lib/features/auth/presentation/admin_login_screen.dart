import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_spacing.dart';
import '../../../core/di/service_providers.dart';
import '../../../core/enums/user_role.dart';
import '../../../core/errors/failures.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/services/storage/browser_storage.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_type_scale.dart';
import '../../../core/theme/brand_colors.dart';
import '../../../core/theme/responsive.dart';
import '../../../core/widgets/brand/app_button.dart';
import '../../../core/widgets/brand/app_text_field.dart';
import '../../../core/widgets/brand/brand_modal.dart';
import '../../settings/presentation/support_providers.dart';
import 'auth_controller.dart';
import 'explore_system_section.dart';

const String _loginCampusPhoto = 'assets/images/login_campus_building.jpg';

/// The seal at the size it is drawn (it is never shown above 80px); the
/// 1024px original is 960 KB.
const String _sealAsset = 'assets/images/gsu_unit_seal_256.png';

const double _scrollToTopThreshold = 200;

/// Desktop split: the photograph's share of the width, then the form's.
const int _photoFlex = 58;
const int _formFlex = 42;

/// The desktop hero is never shorter than this, so the form, with a
/// notice and both field errors showing, still fits beside the photo.
const double _heroMinHeight = 760;
const double _heroMinHeightLaptop = 560;

/// The form's widest, on every screen: a comfortable line for 16px text.
const double _formMaxWidth = 420;

/// The photograph's height above the form on a phone and on a tablet.
const double _bannerHeightMobile = 200;
const double _bannerHeightTablet = 240;

/// The seal beside the university's name: on the desktop photo, and in
/// the compact banner.
const double _sealSizeLarge = 84;
const double _sealSizeLaptop = 64;
const double _sealSizeSmall = 48;

/// A laptop's window (2026-12-05): wide enough for the desktop split, but
/// short, or narrower than a large monitor. Everything on the page steps
/// down a size — the header, the photograph's words, the form's heading,
/// its gaps and its button — so the whole sign-in fits without scrolling
/// (seen too big on a 1280 x 720 laptop window). A large monitor and a
/// phone keep their sizes.
bool _laptop(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  return ScreenSize.of(size.width).isDesktop &&
      (size.height < 820 || size.width < 1360);
}

/// The page's one theme: the brand scheme and type scale, light only.
final ThemeData _publicTheme = AppTheme.public();

/// Administrator sign-in: a full-height campus photograph beside the form
/// on a desktop, and a short photo banner above it on a tablet or phone.
/// The page continues below with what GSUhub does
/// ([ExploreSystemSection]).
///
/// There is deliberately no sign-up link — manuscript §1.5 limits access
/// to authorized accounts, and administrators are provisioned rather than
/// self-registered (see docs/firebase_setup.md §3.2).
class AdminLoginScreen extends ConsumerStatefulWidget {
  const AdminLoginScreen({
    super.key,
    this.redirectTo,
    this.showInactivityNotice = false,
  });

  /// Where to send the user after a successful sign-in. Set by the route
  /// guard when it intercepts a deep link, so pasting an admin URL while
  /// logged out lands on the intended page rather than the dashboard.
  final String? redirectTo;

  /// Shows the signed-out notice only on visits explicitly marked as idle.
  final bool showInactivityNotice;

  /// The sign-in form, for tests that measure it.
  static const Key cardKey = ValueKey('admin-login-card');

  /// The campus photograph used by the desktop panel and the compact
  /// banner.
  static const String backgroundPhoto = _loginCampusPhoto;

  /// What "Remember me" keeps in this browser (2026-12-05): whether it was
  /// ticked, and the email signed in with, to fill in next time.
  static const String rememberKey = 'admin-login.remember';
  static const String rememberedEmailKey = 'admin-login.email';

  @override
  ConsumerState<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends ConsumerState<AdminLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  late final _passwordFocus = FocusNode(onKeyEvent: _handlePasswordKeyEvent);
  final _pageScrollController = ScrollController();
  final _loginAnchorKey = GlobalKey();
  final _processSectionKey = GlobalKey();
  final _exploreSectionKey = GlobalKey();
  bool _obscurePassword = true;
  bool _showScrollToTop = false;
  bool _capsLockOn = false;
  bool _inactivityNoticeDismissed = false;
  bool _genericLoginFailure = false;
  bool _submissionInFlight = false;
  bool _imagesPrecached = false;

  /// "Remember me": keep this sign-in after the browser closes, and fill
  /// in the email next time. Off unless it was left on last time.
  bool _rememberMe = false;

  @override
  void initState() {
    super.initState();
    final storage = ref.read(browserStorageProvider);
    _rememberMe = storage.read(AdminLoginScreen.rememberKey) == 'yes';
    final email = storage.read(AdminLoginScreen.rememberedEmailKey);
    if (_rememberMe && email != null && email.isNotEmpty) {
      _emailController.text = email;
    }
    _pageScrollController.addListener(_handlePageScroll);
    _passwordFocus.addListener(_syncCapsLockState);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Decoded before the first frame needs them, so the photograph and
    // the marks appear with the page rather than after it.
    if (_imagesPrecached) return;
    _imagesPrecached = true;
    for (final asset in const [
      _loginCampusPhoto,
      _sealAsset,
      ExploreTopBar.wordmarkAsset,
    ]) {
      precacheImage(AssetImage(asset), context);
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _passwordFocus.removeListener(_syncCapsLockState);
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

  void _scrollToProcess() => _scrollBelowHeader(_processSectionKey);

  /// "Explore the system", in the header: the page past the sign-in.
  void _scrollToExplore() => _scrollBelowHeader(_exploreSectionKey);

  void _scrollBelowHeader(GlobalKey key) {
    final target = key.currentContext?.findRenderObject();
    if (target == null || !_pageScrollController.hasClients) return;

    // Below the floating header, with some air (2026-12-05): the page
    // runs up behind the header, so a plain ensureVisible would leave the
    // heading under it.
    final viewport = RenderAbstractViewport.maybeOf(target);
    if (viewport == null) return;
    final position = _pageScrollController.position;
    final offset =
        viewport.getOffsetToReveal(target, 0).offset -
        ExploreTopBar.height -
        AppSpacing.lg;
    _pageScrollController.animateTo(
      offset.clamp(position.minScrollExtent, position.maxScrollExtent),
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeInOutCubic,
    );
  }

  void _scrollToLogin() {
    final loginContext = _loginAnchorKey.currentContext;
    if (loginContext == null) {
      _scrollToTop();
      return;
    }

    Scrollable.ensureVisible(
      loginContext,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeInOutCubic,
    );
  }

  void _scrollToTop() {
    if (_pageScrollController.hasClients) {
      _pageScrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOutCubic,
      );
    }
  }

  Future<void> _submit() async {
    if (_submissionInFlight) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    _submissionInFlight = true;
    _genericLoginFailure = true;
    final router = GoRouter.of(context);
    final navigator = Navigator.of(context, rootNavigator: true);
    final redirectTarget = widget.redirectTo ?? RoutePaths.adminDashboard;
    final signedInEmail = _emailController.text.trim();
    // Read now: signing in sends the router to the dashboard, which can
    // unmount this page before the choice is saved, and `ref` is unusable
    // once it is (2026-12-11).
    final storage = ref.read(browserStorageProvider);
    final successDialog = RawDialogRoute<void>(
      barrierDismissible: false,
      barrierColor: BrandColors.navy950.withValues(alpha: 0.54),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (_, _, _) => Theme(
        data: _publicTheme,
        child: _LoginSuccessDialog(email: signedInEmail),
      ),
      transitionBuilder: (context, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
            child: RepaintBoundary(child: child),
          ),
        );
      },
    );
    try {
      // How long the sign-in lasts is set before it is made: with
      // "Remember me", after the browser closes; without, until the tab
      // does.
      final remember = _rememberMe;
      await ref
          .read(signInPersistenceProvider)
          .keepSignedIn(remember: remember);
      if (!mounted) return;
      final user = await ref
          .read(authControllerProvider.notifier)
          .signIn(
            email: _emailController.text,
            password: _passwordController.text,
            // The GSU Administrator's page alone (2026-12-20): a faculty
            // or Utility account is turned away here, never let in with
            // an "admin console" welcome over its own home.
            onlyRoles: const {UserRole.admin},
          );

      if (user == null) return;
      _saveRememberChoice(storage, remember: remember, email: signedInEmail);

      TextInput.finishAutofillContext();
      await navigator.push<void>(successDialog);
      if (!mounted) return;
      router.go(redirectTarget);
    } finally {
      _submissionInFlight = false;
    }
  }

  /// Keeps the choice, and the email with it, in this browser; unticked,
  /// forgets the email.
  static void _saveRememberChoice(
    BrowserStorage storage, {
    required bool remember,
    required String email,
  }) {
    storage
      ..write(AdminLoginScreen.rememberKey, remember ? 'yes' : 'no')
      ..write(AdminLoginScreen.rememberedEmailKey, remember ? email : '');
  }

  KeyEventResult _handlePasswordKeyEvent(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.capsLock) {
      _syncCapsLockState();
    }
    return KeyEventResult.ignored;
  }

  void _syncCapsLockState() {
    final isOn =
        _passwordFocus.hasFocus &&
        HardwareKeyboard.instance.lockModesEnabled.contains(
          KeyboardLockMode.capsLock,
        );
    if (mounted && _capsLockOn != isOn) {
      setState(() => _capsLockOn = isOn);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(authControllerProvider);
    final supportContact = ref.watch(supportContactProvider);
    final version = ref.watch(appVersionProvider).value;
    final form = _SignInForm(
      key: AdminLoginScreen.cardKey,
      formKey: _formKey,
      emailController: _emailController,
      passwordController: _passwordController,
      passwordFocus: _passwordFocus,
      obscurePassword: _obscurePassword,
      onToggleObscure: () =>
          setState(() => _obscurePassword = !_obscurePassword),
      state: state,
      genericError: _genericLoginFailure,
      onSubmit: _submit,
      onForgotPassword: _showPasswordReset,
      // Whenever the session was ended for them: idle (which also marks
      // the address, to return to the page) and, on the plain sign-in
      // page, an account deactivated or given another role.
      showInactivityNotice:
          !_inactivityNoticeDismissed && state.sessionNotice != null,
      inactivityNotice: state.sessionNotice,
      onDismissInactivityNotice: () =>
          setState(() => _inactivityNoticeDismissed = true),
      capsLockOn: _capsLockOn,
      rememberMe: _rememberMe,
      onRememberMeChanged: (value) => setState(() => _rememberMe = value),
    );
    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 200);

    return Theme(
      data: _publicTheme,
      child: Scaffold(
        backgroundColor: BrandColors.white,
        // The hero runs up behind the floating header (2026-12-05), so the
        // panel sits on the photograph; each hero keeps its own words
        // clear of it.
        extendBodyBehindAppBar: true,
        appBar: ExploreTopBar(
          backgroundPhoto: _loginCampusPhoto,
          compact: _laptop(context),
          onExplore: _scrollToExplore,
        ),
        body: Stack(
          fit: StackFit.expand,
          children: [
            SafeArea(
              top: false,
              bottom: false,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final size = ScreenSize.of(constraints.maxWidth);
                  // The header's height, and any notch above it.
                  final topInset = MediaQuery.paddingOf(context).top;
                  final hero = size.isDesktop
                      ? _DesktopHero(
                          minHeight: math.max(
                            constraints.maxHeight,
                            _laptop(context)
                                ? _heroMinHeightLaptop
                                : _heroMinHeight,
                          ),
                          wide:
                              constraints.maxWidth >=
                              ScreenSize.contentMaxWidth + 240,
                          topInset: topInset,
                          form: form,
                        )
                      : _CompactHero(
                          size: size,
                          topInset: topInset,
                          form: form,
                        );

                  return SingleChildScrollView(
                    controller: _pageScrollController,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    child: Column(
                      children: [
                        KeyedSubtree(key: _loginAnchorKey, child: hero),
                        const HeroSeam(),
                        ExploreSystemSection(
                          key: _exploreSectionKey,
                          scrollController: _pageScrollController,
                          processKey: _processSectionKey,
                          onSignIn: _scrollToLogin,
                          onSeeHowItWorks: _scrollToProcess,
                          supportContact: supportContact,
                          version: version,
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Positioned(
              right: AppSpacing.xl,
              bottom: AppSpacing.xl,
              child: AnimatedSlide(
                offset: _showScrollToTop ? Offset.zero : const Offset(0, 0.35),
                duration: motion,
                curve: Curves.easeOutCubic,
                child: AnimatedOpacity(
                  opacity: _showScrollToTop ? 1 : 0,
                  duration: motion,
                  child: IgnorePointer(
                    ignoring: !_showScrollToTop,
                    child: FloatingActionButton.small(
                      heroTag: 'admin-login-scroll-to-top',
                      tooltip: 'Back to top',
                      onPressed: _scrollToTop,
                      backgroundColor: BrandColors.white,
                      foregroundColor: BrandColors.navy800,
                      hoverColor: BrandColors.navy50,
                      elevation: 2,
                      hoverElevation: 4,
                      shape: const RoundedRectangleBorder(
                        borderRadius: AppRadius.large,
                        side: BorderSide(color: BrandColors.line),
                      ),
                      child: const Icon(Icons.keyboard_arrow_up_rounded),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showPasswordReset() async {
    final email = await showDialog<String>(
      context: context,
      barrierColor: BrandColors.navy950.withValues(alpha: 0.54),
      builder: (_) => Theme(
        data: _publicTheme,
        child: _PasswordResetDialog(initialEmail: _emailController.text),
      ),
    );

    if (email == null || !mounted) return;

    setState(() => _genericLoginFailure = false);
    await ref.read(authControllerProvider.notifier).sendPasswordReset(email);
  }
}

/// Shared email validation, also used by the reset dialog and the phone
/// sign-in.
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
  if (value.length < 8) return 'Password must be at least 8 characters.';
  return null;
}

// ---------------------------------------------------------------------------
// Layout
// ---------------------------------------------------------------------------

/// Desktop: the photograph edge to edge on the left, the form on a plain
/// white surface on the right, together at least the window's height.
///
/// The photograph is laid behind the row rather than in it, so it always
/// matches the form's height, however tall a notice or errors make it,
/// without measuring intrinsic sizes.
class _DesktopHero extends StatelessWidget {
  const _DesktopHero({
    required this.minHeight,
    required this.wide,
    required this.topInset,
    required this.form,
  });

  final double minHeight;

  /// The floating header's height: the photograph runs up behind it, the
  /// words and the form start below it.
  final double topInset;

  /// A large monitor: the photo's headline a size up, more air round the
  /// form.
  final bool wide;
  final Widget form;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: _photoFlex,
              child: _FadeSlideIn(
                rise: 0,
                duration: const Duration(milliseconds: 400),
                child: _CampusPhotoPanel(wide: wide, topInset: topInset),
              ),
            ),
            const Expanded(flex: _formFlex, child: _LoginFormBackdrop()),
          ],
        ),
      ),
      Row(
        children: [
          const Spacer(flex: _photoFlex),
          Expanded(
            flex: _formFlex,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: minHeight),
              child: Center(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    wide ? AppSpacing.huge : AppSpacing.xxxl,
                    topInset + AppSpacing.lg,
                    wide ? AppSpacing.huge : AppSpacing.xxxl,
                    AppSpacing.lg,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: _formMaxWidth),
                    child: _FadeSlideIn(
                      delay: const Duration(milliseconds: 80),
                      child: form,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ],
  );
}

/// A quiet diagonal pattern behind the sign-in form, matching the glass
/// header without competing with the form itself.
class _LoginFormBackdrop extends StatelessWidget {
  const _LoginFormBackdrop();

  @override
  Widget build(BuildContext context) => const CustomPaint(
    foregroundPainter: _LoginBackdropPainter(),
    child: ColoredBox(color: BrandColors.white),
  );
}

class _LoginBackdropPainter extends CustomPainter {
  const _LoginBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = BrandColors.navy50.withValues(alpha: 0.62);
    final upperBand = Path()
      ..moveTo(size.width * 0.7, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height * 0.18)
      ..lineTo(size.width * 0.28, size.height * 0.92)
      ..lineTo(size.width * 0.12, size.height * 0.92)
      ..close();
    final lowerBand = Path()
      ..moveTo(size.width, size.height * 0.42)
      ..lineTo(size.width, size.height * 0.68)
      ..lineTo(size.width * 0.74, size.height * 0.94)
      ..lineTo(size.width * 0.56, size.height * 0.94)
      ..close();
    canvas
      ..drawPath(upperBand, paint)
      ..drawPath(lowerBand, paint);
  }

  @override
  bool shouldRepaint(_LoginBackdropPainter oldDelegate) => false;
}

/// Tablet and phone: a short photo banner with the seal and name, then
/// the form on white, full width, without a card around it.
class _CompactHero extends StatelessWidget {
  const _CompactHero({
    required this.size,
    required this.topInset,
    required this.form,
  });

  final ScreenSize size;

  /// The floating header's height, which the banner runs up behind.
  final double topInset;
  final Widget form;

  @override
  Widget build(BuildContext context) {
    final gutter = size.gutter;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height:
              topInset +
              (size.isMobile ? _bannerHeightMobile : _bannerHeightTablet),
          child: Stack(
            fit: StackFit.expand,
            children: [
              const _CampusPhoto(),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x26081A33), Color(0xE0081A33)],
                  ),
                ),
              ),
              Positioned(
                left: gutter,
                right: gutter,
                bottom: AppSpacing.xl,
                child: const _UniversityLockup(sealSize: _sealSizeSmall),
              ),
            ],
          ),
        ),
        ColoredBox(
          color: BrandColors.white,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: gutter,
              vertical: size.isMobile ? AppSpacing.xxl : AppSpacing.xxxl,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _formMaxWidth),
                child: _FadeSlideIn(child: form),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CampusPhoto extends StatelessWidget {
  const _CampusPhoto();

  @override
  Widget build(BuildContext context) => const Image(
    image: AssetImage(_loginCampusPhoto),
    fit: BoxFit.cover,
    alignment: Alignment(0, 0.2),
    semanticLabel: 'Davao Oriental State University campus building',
  );
}

/// The desktop photograph: the campus under a navy wash, darker at the
/// top for the seal and at the bottom for the headline, with the
/// university's red and navy in two bands across the lower corner
/// (2026-12-05). The page's one gradient.
class _CampusPhotoPanel extends StatelessWidget {
  const _CampusPhotoPanel({required this.wide, required this.topInset});

  final bool wide;

  /// The floating header's height: the seal starts below it.
  final double topInset;

  @override
  Widget build(BuildContext context) {
    final laptop = _laptop(context);
    final inset = wide ? AppSpacing.huge : AppSpacing.xxxl;
    final headline = laptop
        ? AppTypeScale.displaySmall
        : wide
        ? AppTypeScale.displayLarge
        : AppTypeScale.displayMedium;
    return Stack(
      fit: StackFit.expand,
      children: [
        const _CampusPhoto(),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xB3081A33), Color(0x33081A33), Color(0xF2081A33)],
              stops: [0, 0.4, 1],
            ),
          ),
        ),
        // Low in the corner, under the words' left edge rather than across
        // them: smaller on a laptop, where the words sit lower.
        Positioned(
          left: 0,
          bottom: 0,
          width: laptop ? 180 : 260,
          height: laptop ? 110 : 160,
          child: const ExcludeSemantics(
            child: CustomPaint(painter: _CornerBandsPainter()),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            inset,
            topInset + (laptop ? AppSpacing.xl : AppSpacing.xxl),
            inset,
            laptop ? AppSpacing.xxxl : inset + AppSpacing.xl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _UniversityLockup(
                sealSize: laptop ? _sealSizeLaptop : _sealSizeLarge,
              ),
              const Spacer(),
              ConstrainedBox(
                // Two lines, broken as designed: "Keeping the DOrSU /
                // campus in working order."
                constraints: BoxConstraints(maxWidth: laptop ? 470 : 720),
                child: Text(
                  'Keeping the DOrSU campus in working order.',
                  style: headline.copyWith(
                    color: BrandColors.white,
                    fontWeight: FontWeight.w800,
                    height: 1.12,
                    shadows: const [
                      Shadow(
                        color: Color(0x66081A33),
                        blurRadius: 18,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: laptop ? AppSpacing.lg : AppSpacing.xl),
              Container(
                width: laptop ? 104 : 132,
                height: laptop ? 5 : 6,
                decoration: const BoxDecoration(
                  color: BrandColors.gold500,
                  borderRadius: BorderRadius.all(Radius.circular(3)),
                ),
              ),
              SizedBox(height: laptop ? AppSpacing.lg : AppSpacing.xl),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 500),
                child: Text(
                  'Facility reports, work orders, materials and maintenance '
                  'staff for the General Services Unit.',
                  style:
                      (laptop
                              ? AppTypeScale.bodyMedium
                              : AppTypeScale.bodyLarge)
                          .copyWith(
                            color: BrandColors.white.withValues(alpha: 0.9),
                            height: 1.5,
                          ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Two bands across the photograph's lower corner: the university's red,
/// and navy beneath it.
class _CornerBandsPainter extends CustomPainter {
  const _CornerBandsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final navy = Path()
      ..moveTo(0, h * 0.42)
      ..lineTo(w * 0.78, h)
      ..lineTo(0, h)
      ..close();
    final red = Path()
      ..moveTo(0, h * 0.2)
      ..lineTo(w * 0.86, h)
      ..lineTo(w * 0.74, h)
      ..lineTo(0, h * 0.34)
      ..close();
    canvas
      ..drawPath(
        navy,
        Paint()..color = BrandColors.navy800.withValues(alpha: 0.92),
      )
      ..drawPath(red, Paint()..color = const Color(0xFFC8102E));
  }

  @override
  bool shouldRepaint(_CornerBandsPainter oldDelegate) => false;
}

/// The seal, a gold rule, and the university's and the unit's names, on
/// a dark photograph.
class _UniversityLockup extends StatelessWidget {
  const _UniversityLockup({required this.sealSize});

  final double sealSize;

  @override
  Widget build(BuildContext context) {
    final large = sealSize >= _sealSizeLaptop;
    return Row(
      children: [
        Container(
          width: sealSize,
          height: sealSize,
          padding: const EdgeInsets.all(3),
          decoration: const BoxDecoration(
            color: BrandColors.white,
            shape: BoxShape.circle,
            boxShadow: AppShadows.lifted,
          ),
          child: ClipOval(
            child: Image.asset(
              _sealAsset,
              fit: BoxFit.contain,
              semanticLabel:
                  'Seal of the General Services Unit, Davao Oriental State '
                  'University',
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.lg),
        Container(
          width: 3,
          height: sealSize * 0.66,
          decoration: const BoxDecoration(
            color: BrandColors.gold500,
            borderRadius: BorderRadius.all(Radius.circular(2)),
          ),
        ),
        const SizedBox(width: AppSpacing.lg),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Davao Oriental State University',
                style:
                    (large ? AppTypeScale.titleLarge : AppTypeScale.titleMedium)
                        .copyWith(
                          color: BrandColors.white,
                          fontWeight: FontWeight.w700,
                        ),
              ),
              const SizedBox(height: 2),
              Text(
                'General Services Unit',
                style: (large ? AppTypeScale.bodyLarge : AppTypeScale.bodySmall)
                    .copyWith(color: BrandColors.white.withValues(alpha: 0.88)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Fades its child in, rising a little, once, when first built. Nothing
/// moves when the person has asked their system for reduced motion.
class _FadeSlideIn extends StatelessWidget {
  const _FadeSlideIn({
    required this.child,
    this.duration = const Duration(milliseconds: 350),
    this.delay = Duration.zero,
    this.rise = 10,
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

// ---------------------------------------------------------------------------
// The form
// ---------------------------------------------------------------------------

class _SignInForm extends StatelessWidget {
  const _SignInForm({
    required this.formKey,
    required this.emailController,
    required this.passwordController,
    required this.passwordFocus,
    required this.obscurePassword,
    required this.onToggleObscure,
    required this.state,
    required this.genericError,
    required this.onSubmit,
    required this.onForgotPassword,
    required this.showInactivityNotice,
    required this.inactivityNotice,
    required this.onDismissInactivityNotice,
    required this.capsLockOn,
    required this.rememberMe,
    required this.onRememberMeChanged,
    super.key,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final FocusNode passwordFocus;
  final bool obscurePassword;
  final VoidCallback onToggleObscure;
  final LoginState state;
  final bool genericError;
  final Future<void> Function() onSubmit;
  final Future<void> Function() onForgotPassword;
  final bool showInactivityNotice;
  final String? inactivityNotice;
  final VoidCallback onDismissInactivityNotice;
  final bool capsLockOn;
  final bool rememberMe;
  final ValueChanged<bool> onRememberMeChanged;

  @override
  Widget build(BuildContext context) {
    final submitting = state.isSubmitting;
    final notices = <Widget>[
      if (state.errorMessage != null)
        _Notice(
          key: const ValueKey('login-error'),
          // Every failure reads the same, so the page tells a stranger
          // nothing — except an account turned away for its role, whose
          // password was right: it is told where to sign in instead.
          message:
              genericError &&
                  state.errorMessage != WrongSignInPageFailure.consoleMessage
              ? 'Invalid email or password'
              : state.errorMessage!,
          tone: _NoticeTone.error,
        ),
      if (showInactivityNotice && inactivityNotice != null)
        _Notice(
          key: const ValueKey('inactivity-notice'),
          message: inactivityNotice!,
          tone: _NoticeTone.info,
          icon: Icons.timer_off_outlined,
          onDismiss: onDismissInactivityNotice,
        ),
      if (state.infoMessage != null)
        _Notice(
          key: const ValueKey('login-info'),
          message: state.infoMessage!,
          tone: _NoticeTone.success,
          icon: Icons.mark_email_read_outlined,
        ),
    ];

    final laptop = _laptop(context);
    return FocusTraversalGroup(
      child: AutofillGroup(
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _FormHeader(),
              SizedBox(height: laptop ? AppSpacing.xl : AppSpacing.xxl),
              _AnimatedNotices(notices: notices),
              AppTextField(
                label: 'Email',
                hint: 'name@dorsu.edu.ph',
                controller: emailController,
                prefixIcon: Icons.mail_outline_rounded,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.username],
                validator: validateEmail,
                enabled: !submitting,
                textInputAction: TextInputAction.next,
                onSubmitted: (_) => passwordFocus.requestFocus(),
              ),
              SizedBox(height: laptop ? AppSpacing.lg : AppSpacing.xl),
              AppTextField(
                label: 'Password',
                hint: 'At least 8 characters',
                controller: passwordController,
                focusNode: passwordFocus,
                prefixIcon: Icons.lock_outline_rounded,
                obscureText: obscurePassword,
                autofillHints: const [AutofillHints.password],
                validator: validatePassword,
                enabled: !submitting,
                textInputAction: TextInputAction.done,
                // Enter in the password field signs in.
                onSubmitted: (_) => onSubmit(),
                suffix: IconButton(
                  onPressed: onToggleObscure,
                  icon: Icon(
                    obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 20,
                  ),
                  tooltip: obscurePassword ? 'Show password' : 'Hide password',
                ),
              ),
              if (capsLockOn) const _CapsLockWarning(),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: _RememberMe(
                        value: rememberMe,
                        onChanged: submitting ? null : onRememberMeChanged,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  _ForgotPasswordLink(
                    onPressed: submitting ? null : onForgotPassword,
                  ),
                ],
              ),
              SizedBox(height: laptop ? AppSpacing.lg : AppSpacing.xl),
              _LoginButton(
                onPressed: onSubmit,
                loading: submitting,
                height: laptop ? 48 : 56,
              ),
              SizedBox(height: laptop ? AppSpacing.lg : AppSpacing.xxl),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Icon(
                      Icons.shield_outlined,
                      size: 20,
                      color: BrandColors.ink500,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Authorized GSU administrators only. For access, '
                      'contact your GSU administrator.',
                      style: AppTypeScale.bodySmall.copyWith(
                        color: BrandColors.ink600,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FormHeader extends StatelessWidget {
  const _FormHeader();

  @override
  Widget build(BuildContext context) {
    final laptop = _laptop(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // The role, as a quiet label above the heading.
        Text(
          'ADMINISTRATOR',
          style: (laptop ? AppTypeScale.labelMedium : AppTypeScale.labelLarge)
              .copyWith(
                color: BrandColors.gold700,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
              ),
        ),
        SizedBox(height: laptop ? AppSpacing.sm : AppSpacing.md),
        Semantics(
          header: true,
          child: Text(
            'Welcome back',
            style:
                (laptop
                        ? AppTypeScale.headlineLarge
                        : AppTypeScale.displaySmall)
                    .copyWith(
                      color: BrandColors.navy900,
                      fontWeight: FontWeight.w800,
                      height: 1.15,
                    ),
          ),
        ),
        SizedBox(height: laptop ? AppSpacing.sm : AppSpacing.md),
        Text(
          'Sign in to the General Services Unit Hub',
          style: (laptop ? AppTypeScale.bodyMedium : AppTypeScale.bodyLarge)
              .copyWith(color: BrandColors.ink500),
        ),
      ],
    );
  }
}

class _CapsLockWarning extends StatelessWidget {
  const _CapsLockWarning();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.sm),
    child: Semantics(
      liveRegion: true,
      label: 'Caps Lock is on',
      child: ExcludeSemantics(
        child: Row(
          children: [
            const Icon(
              Icons.keyboard_capslock_rounded,
              size: 18,
              color: BrandColors.warning,
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              'Caps Lock is on',
              style: AppTypeScale.bodySmall.copyWith(
                color: BrandColors.warning,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// "Remember me": a box and its words, both one target, read out as one
/// checkbox. Ticked, the sign-in outlives the browser and the email is
/// filled in next time.
class _RememberMe extends StatelessWidget {
  const _RememberMe({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final onChanged = this.onChanged;
    return Tooltip(
      message:
          'Stay signed in on this browser, and fill in your email next '
          'time. Leave it off on a shared computer.',
      waitDuration: const Duration(milliseconds: 600),
      child: MergeSemantics(
        child: InkWell(
          key: const ValueKey('remember-me'),
          onTap: onChanged == null ? null : () => onChanged(!value),
          borderRadius: AppRadius.medium,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox.square(
                  dimension: 24,
                  child: Checkbox(
                    value: value,
                    onChanged: onChanged == null
                        ? null
                        : (checked) => onChanged(checked ?? false),
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                    activeColor: BrandColors.navy900,
                    side: const BorderSide(
                      color: BrandColors.ink400,
                      width: 1.5,
                    ),
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.all(Radius.circular(5)),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm + 2),
                Flexible(
                  child: Text(
                    'Remember me',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypeScale.labelLarge.copyWith(
                      color: BrandColors.ink700,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A text link that underlines on hover. No padding, so its text lines up
/// with the field's right edge.
class _ForgotPasswordLink extends StatelessWidget {
  const _ForgotPasswordLink({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onPressed,
    style: ButtonStyle(
      padding: const WidgetStatePropertyAll(EdgeInsets.zero),
      minimumSize: const WidgetStatePropertyAll(
        Size(AppSpacing.xxxl, AppSpacing.xxxl),
      ),
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      foregroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.hovered)
            ? BrandColors.navy700
            : BrandColors.navy900,
      ),
      textStyle: WidgetStateProperty.resolveWith(
        (states) => AppTypeScale.labelLarge.copyWith(
          fontWeight: FontWeight.w700,
          decoration:
              states.contains(WidgetState.hovered) ||
                  states.contains(WidgetState.focused)
              ? TextDecoration.underline
              : TextDecoration.none,
        ),
      ),
    ),
    child: const Text('Forgot password?', maxLines: 1, softWrap: false),
  );
}

/// The form's one action: LOGIN and an arrow, navy, the form's width.
/// While the sign-in is being checked it keeps its colour and shows a
/// spinner, and cannot be pressed again.
class _LoginButton extends StatelessWidget {
  const _LoginButton({
    required this.onPressed,
    required this.loading,
    required this.height,
  });

  final Future<void> Function() onPressed;
  final bool loading;
  final double height;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: loading,
    child: SizedBox(
      width: double.infinity,
      height: height,
      child: FilledButton(
        onPressed: loading ? null : onPressed,
        style: ButtonStyle(
          elevation: const WidgetStatePropertyAll(0),
          shape: const WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(14)),
            ),
          ),
          textStyle: WidgetStatePropertyAll(
            AppTypeScale.labelLarge.copyWith(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
            ),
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
            (states) => states.contains(WidgetState.focused)
                ? const BorderSide(color: BrandColors.gold500, width: 2)
                : BorderSide.none,
          ),
          mouseCursor: WidgetStatePropertyAll(
            loading ? SystemMouseCursors.progress : SystemMouseCursors.click,
          ),
        ),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 150),
          child: loading
              ? const SizedBox.square(
                  key: ValueKey('busy'),
                  dimension: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.25,
                    color: BrandColors.white,
                  ),
                )
              : const Row(
                  key: ValueKey('label'),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('LOGIN'),
                    SizedBox(width: AppSpacing.sm),
                    Icon(Icons.arrow_forward_rounded, size: 20),
                  ],
                ),
        ),
      ),
    ),
  );
}

enum _NoticeTone { error, info, success }

class _Notice extends StatelessWidget {
  const _Notice({
    required this.message,
    required this.tone,
    this.icon,
    this.onDismiss,
    super.key,
  });

  final String message;
  final _NoticeTone tone;
  final IconData? icon;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final (background, foreground, defaultIcon) = switch (tone) {
      _NoticeTone.error => (
        BrandColors.errorContainer,
        BrandColors.onErrorContainer,
        Icons.error_outline_rounded,
      ),
      _NoticeTone.info => (
        BrandColors.navy50,
        BrandColors.navy800,
        Icons.info_outline_rounded,
      ),
      _NoticeTone.success => (
        BrandColors.successContainer,
        BrandColors.onSuccessContainer,
        Icons.check_circle_outline_rounded,
      ),
    };
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          onDismiss == null ? AppSpacing.md : AppSpacing.xs,
          AppSpacing.md,
        ),
        decoration: BoxDecoration(
          color: background,
          borderRadius: AppRadius.large,
          border: Border.all(color: foreground.withValues(alpha: 0.18)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(icon ?? defaultIcon, size: 20, color: foreground),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                message,
                style: AppTypeScale.bodySmall.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (onDismiss != null)
              IconButton(
                tooltip: 'Dismiss notice',
                onPressed: onDismiss,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints.tightFor(
                  width: AppSpacing.xxl,
                  height: AppSpacing.xxl,
                ),
                padding: EdgeInsets.zero,
                color: foreground,
                icon: const Icon(Icons.close_rounded, size: 18),
              ),
          ],
        ),
      ),
    );
  }
}

/// The form's notices, each sliding open above the fields as it appears
/// and closing as it goes.
class _AnimatedNotices extends StatelessWidget {
  const _AnimatedNotices({required this.notices});

  final List<Widget> notices;

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 220);
    return AnimatedSize(
      duration: duration,
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final notice in notices) ...[
            notice,
            const SizedBox(height: AppSpacing.lg),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Dialogs
// ---------------------------------------------------------------------------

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

  void _send() {
    if (_formKey.currentState?.validate() ?? false) {
      Navigator.of(context).pop(_controller.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    insetPadding: const EdgeInsets.all(AppSpacing.xl),
    titlePadding: const EdgeInsets.fromLTRB(
      AppSpacing.xxl,
      AppSpacing.xxl,
      AppSpacing.xxl,
      AppSpacing.sm,
    ),
    contentPadding: const EdgeInsets.fromLTRB(
      AppSpacing.xxl,
      0,
      AppSpacing.xxl,
      AppSpacing.lg,
    ),
    actionsPadding: const EdgeInsets.fromLTRB(
      AppSpacing.xxl,
      AppSpacing.sm,
      AppSpacing.xxl,
      AppSpacing.xxl,
    ),
    title: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: AppSpacing.xxxl,
          height: AppSpacing.xxxl,
          decoration: const BoxDecoration(
            color: BrandColors.navy100,
            borderRadius: AppRadius.large,
          ),
          child: const Icon(
            Icons.lock_reset_rounded,
            size: 24,
            color: BrandColors.navy800,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        const Text('Reset your password'),
      ],
    ),
    content: SizedBox(
      width: _formMaxWidth,
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              "Enter the email address of your GSUhub account and we'll "
              'send you a link to choose a new password.',
              style: AppTypeScale.bodySmall.copyWith(color: BrandColors.ink600),
            ),
            const SizedBox(height: AppSpacing.xl),
            AppTextField(
              label: 'Email',
              hint: 'name@dorsu.edu.ph',
              controller: _controller,
              autofocus: true,
              prefixIcon: Icons.mail_outline_rounded,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _send(),
              validator: validateEmail,
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        style: const ButtonStyle(
          minimumSize: WidgetStatePropertyAll(
            Size(AppButton.compactHeight * 2, AppButton.compactHeight),
          ),
        ),
        child: const Text('Cancel'),
      ),
      AppButton(label: 'Send link', onPressed: _send, compact: true),
    ],
  );
}

class _LoginSuccessDialog extends StatelessWidget {
  const _LoginSuccessDialog({required this.email});

  final String email;

  @override
  Widget build(BuildContext context) => BrandModal(
    tone: BrandModalTone.success,
    statusIcon: BrandModal.checkIcon,
    eyebrow: 'SIGNED IN',
    title: 'Login successful',
    message: 'Welcome to the GSUhub admin console.',
    body: email.isEmpty ? null : _SignedInAccount(email: email),
    actions: [
      FilledButton(
        autofocus: true,
        style: BrandModal.primaryStyle(),
        onPressed: () => Navigator.of(context).pop(),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Continue'),
            SizedBox(width: AppSpacing.sm),
            Icon(Icons.arrow_forward_rounded, size: 18),
          ],
        ),
      ),
    ],
  );
}

/// The account just signed in to: its initial, its address and its role.
class _SignedInAccount extends StatelessWidget {
  const _SignedInAccount({required this.email});

  final String email;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.md,
      AppSpacing.md,
      AppSpacing.lg,
      AppSpacing.md,
    ),
    decoration: BoxDecoration(
      color: BrandColors.navy50,
      borderRadius: AppRadius.large,
      border: Border.all(color: BrandColors.navy100),
    ),
    child: Row(
      children: [
        Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [BrandColors.navy700, BrandColors.navy900],
            ),
            shape: BoxShape.circle,
          ),
          child: Text(
            email[0].toUpperCase(),
            style: AppTypeScale.titleMedium.copyWith(
              color: BrandColors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                email,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypeScale.labelLarge.copyWith(
                  color: BrandColors.ink900,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Administrator',
                style: AppTypeScale.bodySmall.copyWith(
                  color: BrandColors.ink600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        const Icon(
          Icons.verified_user_rounded,
          size: 20,
          color: BrandColors.gold700,
        ),
      ],
    ),
  );
}
