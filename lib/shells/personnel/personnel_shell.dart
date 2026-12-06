import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_colors.dart';
import '../../core/routing/route_paths.dart';
import '../../core/theme/mobile_theme.dart';
import '../../core/theme/mobile_theme_choice.dart';
import '../../core/utils/result.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/offline_banner.dart';
import '../../features/notifications/presentation/nav_badges.dart';
import '../../features/notifications/presentation/notification_providers.dart';
import '../../features/qr_codes/presentation/qr_scanner_screen.dart';
import '../../features/user_management/presentation/profile_providers.dart';
import '../mobile/brand_header.dart';
import '../mobile/floating_nav_bar.dart';
import '../page_refresh.dart';
import 'personnel_bottom_bar.dart';

/// The personnel app's four tabs (Figures 24 and 25: Home, Tasks,
/// Materials, Profile). Notifications open from the header's bell.
enum PersonnelTab {
  home(
    'Home',
    RoutePaths.personnelDashboard,
    Icons.home_outlined,
    Icons.home_rounded,
  ),
  tasks(
    'Tasks',
    RoutePaths.personnelTasks,
    Icons.assignment_outlined,
    Icons.assignment_rounded,
  ),
  materials(
    'Materials',
    RoutePaths.personnelMaterials,
    Icons.build_outlined,
    Icons.build_rounded,
  ),
  profile(
    'Profile',
    RoutePaths.personnelProfile,
    Icons.person_outline_rounded,
    Icons.person_rounded,
  );

  const PersonnelTab(this.label, this.path, this.icon, this.selectedIcon);

  final String label;
  final String path;
  final IconData icon;
  final IconData selectedIcon;

  /// The tab [location] belongs to, or null. A work order's page sits
  /// under Home, where its card is; My Work Orders too.
  static PersonnelTab? of(String location) {
    if (location.startsWith(RoutePaths.personnelWorkOrders)) {
      return PersonnelTab.home;
    }
    for (final tab in values) {
      if (location == tab.path || location.startsWith('${tab.path}/')) {
        return tab;
      }
    }
    return null;
  }
}

/// The maintenance personnel app's frame (Objective 5.A; Figures 24–25):
/// the GSUhub header above, the floating bottom bar below — its gold "+"
/// opens the scanner (Chris, 2026-10-12) — and the page between.
class PersonnelShell extends ConsumerWidget {
  const PersonnelShell({
    required this.location,
    required this.child,
    super.key,
  });

  final String location;
  final Widget child;

  /// Scans a code and opens what it identifies (5.C).
  static Future<void> scan(BuildContext context, WidgetRef ref) async {
    final code = await ref.read(personnelScanLauncherProvider)(context);
    if (code == null || code.trim().isEmpty || !context.mounted) return;
    await context.push(RoutePaths.personnelScanFor(code.trim()));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = switch (ref.watch(unreadNotificationCountProvider).value) {
      Success(:final value) => value,
      _ => 0,
    };
    // Each tab counts its own unread notices (2026-11-26).
    final badges = badgeCountsOf(unreadNoticesOf(ref), personnelSectionOf);
    final tabs = [
      for (final tab in PersonnelTab.values)
        MobileTab(
          label: tab.label,
          path: tab.path,
          icon: tab.icon,
          selectedIcon: tab.selectedIcon,
          badge: badges[tab.path] ?? 0,
        ),
    ];
    final current = PersonnelTab.of(location);

    // Mobile theme: light, dark or as the phone is set (2026-12-05).
    final platform =
        MediaQuery.maybePlatformBrightnessOf(context) ?? Brightness.light;
    final mobileThemeChoice = ref.watch(mobileThemeChoiceProvider);
    final mobileBrightness = mobileThemeChoice.resolve(platform);

    final page = Scaffold(
      backgroundColor: AppColors.mobilePageBackground,
      extendBody: true,
      body: Column(
        children: [
          Consumer(
            builder: (context, refInner, _) {
              final userInitials = refInner.watch(signedInProfileProvider).whenData(
                (user) => user.fullName
                    .split(' ')
                    .map((word) => word[0])
                    .take(2)
                    .join(),
              ).value;

              return BrandHeader(
                appType: 'Utility',
                unreadCount: unread,
                userInitials: userInitials,
                onProfileTap: () => context.go(RoutePaths.personnelProfile),
              );
            },
          ),
          const OfflineBanner(),
          Expanded(
            child: Semantics(
              container: true,
              child: NavBadgeClearer(
                location: location,
                sectionOf: personnelSectionOf,
                sectionFor: (location) => PersonnelTab.of(location)?.path,
                child: PageRefreshFrame(
                  child: QuickFadePages(fadeAll: false, child: child),
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: PersonnelBottomBar(
        location: location,
        onScan: () => scan(context, ref),
      ),
    );

    // Back from another tab returns Home, rather than closing the app.
    // The bell's notifications too, since they left the tabs (2026-11-26).
    final isOtherTab =
        location != RoutePaths.personnelDashboard &&
        (PersonnelTab.values.any((tab) => tab.path == location) ||
            location == RoutePaths.personnelAlerts);
    final scaffold = !isOtherTab
        ? page
        : PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) context.go(RoutePaths.personnelDashboard);
            },
            child: page,
          );

    return Theme(
      data: buildMobileTheme(mobileBrightness),
      child: scaffold,
    );
  }
}

/// The bottom padding a page inside [PersonnelShell] needs so its last
/// item clears the floating bar.
double personnelBottomInset(BuildContext context) => mobileBottomInset(context);
