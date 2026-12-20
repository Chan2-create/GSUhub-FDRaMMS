import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/constants/app_colors.dart';
import 'core/di/service_providers.dart';
import 'core/routing/app_router.dart';
import 'core/routing/route_guards.dart';
import 'core/routing/route_paths.dart';
import 'core/session/inactivity_monitor.dart';
import 'core/session/session_activity_listener.dart';
import 'core/session/session_warning_overlay.dart';
import 'core/session/session_watch.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/dashboard_tokens.dart';
import 'core/theme/mobile_theme_choice.dart';
import 'core/theme/theme_choice.dart';
import 'core/theme/web_look.dart';
import 'core/widgets/launch_splash.dart';
import 'core/widgets/reduced_motion_transitions.dart';
import 'features/notifications/presentation/push_coordinator.dart';
import 'shells/app_viewport.dart';

/// Where the app opens, or null for the router's default (the admin
/// dashboard).
///
/// The web build is the administrator console. Anything else is the
/// mobile app, which opens on the faculty and staff home; the guard sends
/// a maintenance technician on to their own dashboard (Objective 5). A
/// provider so tests — which never run as web — can boot either one.
final startLocationProvider = Provider<String?>(
  (ref) => kIsWeb ? null : RoutePaths.staffHome,
);

/// Whether the phone apps take the theme chosen in Profile (light, dark,
/// or as the phone is set): yes, since every phone screen draws from the
/// colour tokens (the redesign, 2026-12-05; the Profile choice,
/// 2026-12-07). A provider, so a test can hold them light.
final phoneAppsFollowSystemThemeProvider = Provider<bool>((ref) => true);

/// The app's [GoRouter].
///
/// Rebuilt whenever the auth state changes so the route guard always
/// evaluates against a current session. `GoRouter.redirect` is
/// synchronous and cannot await a lookup, so the resolved user is handed
/// to the guard rather than fetched by it.
///
/// `keepAlive` prevents the router — and with it the entire navigation
/// stack — from being disposed when no widget happens to be listening for
/// a frame.
final appRouterProvider = Provider<GoRouter>((ref) {
  // The guard is published through a listenable rather than rebuilding the
  // router: go_router re-runs `redirect` when this changes, and the single
  // router instance survives sign-in and sign-out. Rebuilding it disposed
  // the live router underneath the open page, so the first navigation after
  // signing in threw "GoRouteInformationProvider was used after disposed".
  final guard = ValueNotifier<AppRouteGuard>(
    const AppRouteGuard(isResolving: true),
  );
  ref.onDispose(guard.dispose);

  // From the moment a session ends, the person is taken as signed out
  // (2026-12-20), while the sign-out itself still waits on the network.
  final ended = ref.read(inactivityMonitorProvider).ended;
  void publish() {
    final auth = ref.read(authStateProvider);
    guard.value = AppRouteGuard(
      user: ended.value ? null : auth.value,
      // `isLoading` covers the gap on a browser refresh while Firebase
      // restores the session. Redirecting to login during that window
      // would sign the user out of their own page on every reload.
      isResolving: auth.isLoading,
    );
  }

  ref.listen(authStateProvider, (_, _) => publish(), fireImmediately: true);
  ended.addListener(publish);
  ref.onDispose(() => ended.removeListener(publish));

  final router = buildAppRouter(
    guardListenable: guard,
    initialLocation: ref.read(startLocationProvider),
  );

  ref.onDispose(router.dispose);
  return router;
}, dependencies: const []);

/// Root widget for GSUhub.
class GsuhubApp extends ConsumerWidget {
  const GsuhubApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appConfigProvider);
    final router = ref.watch(appRouterProvider);
    // Lives as long as the app: notifications for whoever is signed in,
    // and a tapped one opens its report through the router (3.B).
    ref.watch(pushCoordinatorProvider).attach(router.go);
    // And the session: signed out after 15 minutes without activity.
    ref.watch(sessionWatchProvider);

    // Light, dark or as the computer is set (2026-12-02) on the console;
    // on the phone apps as chosen in Profile (2026-12-07; before, only as
    // the phone was set, so Light did nothing on a dark phone). The colour
    // tokens
    // answer with the palette set here, before anything below is drawn.
    // Signed in, too: the sign-in pages stay light — the console's is the
    // manuscript's Figure 13, drawn over its photo — whatever is chosen.
    final signedIn =
        ref.watch(authStateProvider).value != null &&
        !ref.watch(sessionEndedProvider);
    final console = ref.watch(startLocationProvider) == null && signedIn;
    final platform =
        MediaQuery.maybePlatformBrightnessOf(context) ?? Brightness.light;
    final brightness = console
        ? ref.watch(themeChoiceProvider).resolve(platform)
        : signedIn && ref.watch(phoneAppsFollowSystemThemeProvider)
        ? ref.watch(mobileThemeChoiceProvider).resolve(platform)
        : Brightness.light;
    AppColors.brightness = brightness;

    return MaterialApp.router(
      title: config.appName,
      debugShowCheckedModeBanner: false,
      theme: theme(brightness),
      // The tokens switch at once; a theme fading across would not match.
      themeAnimationDuration: Duration.zero,
      routerConfig: router,
      builder: (context, child) => _PaletteRefresh(
        brightness: brightness,
        child: _EmulatorBanner(
          enabled: config.useEmulator,
          // Outermost, so it hears every pointer event, including those on
          // the warning it shows.
          child: SessionActivityListener(
            router: router,
            child: SessionWarningOverlay(
              // The logo while the session is being restored (§38), over
              // the phone apps at their 390-wide design or the console at
              // 90%.
              child: LaunchSplash(
                child: AppViewport(
                  router: router,
                  child: child ?? const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The app's theme; public so tests can check what it sets.
  @visibleForTesting
  ///
  /// The colour tokens must already answer for [brightness]
  /// ([AppColors.brightness]), as they do once [build] has set it.
  /// The web console keeps its own theme; the phone apps take the design
  /// system's (lib/core/theme/app_theme.dart). See [WebLook].
  static ThemeData theme([Brightness brightness = Brightness.light]) =>
      WebLook.on ? _webTheme(brightness) : buildAppTheme(brightness);

  /// The web console's theme (2026-12-04): Plus Jakarta Sans on the
  /// brand navy, with a focus ring on every control.
  static ThemeData _webTheme(Brightness brightness) {
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorSchemeSeed: const Color(0xFF00236F),
      scaffoldBackgroundColor: AppColors.pageBackground,
      fontFamily: 'PlusJakartaSans',
    );

    return base.copyWith(
      // Material's smallest sizes, a step up for reading (2026-11-25):
      // helper and error text under fields, tooltips, small labels.
      // The console is also drawn at 90%, which made 11px read as 10.
      textTheme: base.textTheme.copyWith(
        bodySmall: base.textTheme.bodySmall?.copyWith(fontSize: 13),
        labelMedium: base.textTheme.labelMedium?.copyWith(fontSize: 13),
        labelSmall: base.textTheme.labelSmall?.copyWith(fontSize: 12),
      ),
      // Disabled controls appear throughout the admin UI in 2.A — every
      // nav item and top-bar action that belongs to a later objective —
      // so their treatment is set once here rather than per widget.
      //
      // The box and its words set together, and the box opaque: in dark
      // mode Material's box is light, and the pages that set only the
      // words, in white, could not be read (Chris, 2026-12-16).
      tooltipTheme: TooltipThemeData(
        waitDuration: Duration.zero,
        textStyle: DashText.caption.copyWith(color: DashColors.tooltipInk),
        decoration: BoxDecoration(
          color: DashColors.tooltipBox,
          borderRadius: const BorderRadius.all(Radius.circular(4)),
        ),
      ),
      // Each platform's own page transition, as Flutter chooses it (on
      // Android Material 3's fade-forwards, with predictive back), and
      // none under reduced motion, which the framework does not do by
      // itself (§39).
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: ReducedMotionTransitions(
            PredictiveBackPageTransitionsBuilder(),
          ),
          TargetPlatform.iOS: ReducedMotionTransitions(
            CupertinoPageTransitionsBuilder(),
          ),
          TargetPlatform.macOS: ReducedMotionTransitions(
            CupertinoPageTransitionsBuilder(),
          ),
          TargetPlatform.windows: ReducedMotionTransitions(
            ZoomPageTransitionsBuilder(),
          ),
          TargetPlatform.linux: ReducedMotionTransitions(
            ZoomPageTransitionsBuilder(),
          ),
          TargetPlatform.fuchsia: ReducedMotionTransitions(
            ZoomPageTransitionsBuilder(),
          ),
        },
      ),
      dividerTheme: DividerThemeData(
        color: AppColors.border,
        space: 1,
        thickness: 1,
      ),
      // Keyboard focus, visible on every control (2026-12-01): Material's
      // own focus layer is a faint tint. Buttons gain a 2px ring while
      // focused; rows, tiles and links a stronger tint.
      focusColor: AppColors.primary.withValues(alpha: 0.16),
      textButtonTheme: TextButtonThemeData(style: _focusRing()),
      filledButtonTheme: FilledButtonThemeData(style: _focusRing()),
      elevatedButtonTheme: ElevatedButtonThemeData(style: _focusRing()),
      iconButtonTheme: IconButtonThemeData(style: _focusRing()),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: _focusRing(normal: BorderSide(color: base.colorScheme.outline)),
      ),
    );
  }

  /// A 2px primary ring while focused, [normal] otherwise.
  static ButtonStyle _focusRing({BorderSide? normal}) => ButtonStyle(
    side: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.focused)
          ? BorderSide(color: AppColors.primary, width: 2)
          : normal,
    ),
  );
}

/// Has everything beneath draw again when the palette changes (2026-12-02).
///
/// The colour tokens are read in each widget's build, so a widget that
/// does not rebuild keeps the old palette. Rebuilding everything once is
/// what a palette change needs, and keeps every page's state, unlike
/// mounting the tree afresh: what is typed in a form, where a list is
/// scrolled.
class _PaletteRefresh extends StatefulWidget {
  const _PaletteRefresh({required this.brightness, required this.child});

  final Brightness brightness;
  final Widget child;

  @override
  State<_PaletteRefresh> createState() => _PaletteRefreshState();
}

class _PaletteRefreshState extends State<_PaletteRefresh> {
  @override
  void didUpdateWidget(_PaletteRefresh old) {
    super.didUpdateWidget(old);
    if (old.brightness == widget.brightness) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) (context as Element).visitChildren(_rebuild);
    });
  }

  static void _rebuild(Element element) {
    element
      ..markNeedsBuild()
      ..visitChildren(_rebuild);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Marks the UI unmistakably when the app is talking to the local Auth
/// emulator and Supabase stack.
///
/// Without this, emulator and live builds are visually identical, and the
/// two failure modes that follow are both bad: trusting seeded test data
/// as if it were real, or writing test records into the live project
/// during a demo.
class _EmulatorBanner extends StatelessWidget {
  const _EmulatorBanner({required this.enabled, required this.child});

  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    return Banner(
      message: 'EMULATOR',
      location: BannerLocation.topStart,
      color: Colors.deepOrange,
      child: child,
    );
  }
}
