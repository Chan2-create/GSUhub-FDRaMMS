import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/constants/app_colors.dart';
import 'core/di/service_providers.dart';
import 'core/routing/app_router.dart';
import 'core/routing/route_guards.dart';
import 'core/routing/route_paths.dart';
import 'core/session/session_activity_listener.dart';
import 'core/session/session_warning_overlay.dart';
import 'core/session/session_watch.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_choice.dart';
import 'core/widgets/launch_splash.dart';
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

/// Whether the phone apps follow the phone's light or dark setting
/// (2026-12-05). Off until every phone screen draws from the colour
/// tokens (the redesign's Phase 3); the redesign's screenshots turn it on
/// to preview them.
final phoneAppsFollowSystemThemeProvider = Provider<bool>(
  (ref) => const bool.fromEnvironment('GSUHUB_PHONE_DARK'),
);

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

  ref.listen(authStateProvider, (previous, next) {
    guard.value = AppRouteGuard(
      user: next.value,
      // `isLoading` covers the gap on a browser refresh while Firebase
      // restores the session. Redirecting to login during that window
      // would sign the user out of their own page on every reload.
      isResolving: next.isLoading,
    );
  }, fireImmediately: true);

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

    // Light, dark or as the computer is set (2026-12-02), on the console
    // only: the phone apps stay light. The colour tokens answer with the
    // palette set here, before anything below is drawn.
    // Signed in, too: the sign-in page is the manuscript's Figure 13, drawn
    // light over its photo, whatever is chosen.
    final signedIn = ref.watch(authStateProvider).value != null;
    final console = ref.watch(startLocationProvider) == null && signedIn;
    final platform =
        MediaQuery.maybePlatformBrightnessOf(context) ?? Brightness.light;
    final brightness = console
        ? ref.watch(themeChoiceProvider).resolve(platform)
        : signedIn && ref.watch(phoneAppsFollowSystemThemeProvider)
        ? platform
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
  static ThemeData theme([Brightness brightness = Brightness.light]) =>
      // The design system's theme (2026-12-05): lib/core/theme/app_theme.dart.
      buildAppTheme(brightness);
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
