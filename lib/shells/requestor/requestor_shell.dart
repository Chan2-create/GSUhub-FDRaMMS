import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_colors.dart';
import '../../core/routing/route_paths.dart';
import '../../core/theme/mobile_theme.dart';
import '../../core/utils/initials.dart';
import '../../core/utils/result.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/offline_banner.dart';
import '../../features/notifications/presentation/notification_providers.dart';
import '../../features/user_management/presentation/profile_providers.dart';
import '../mobile/brand_header.dart';
import '../mobile/mobile_bottom_bar.dart' show mobileBottomInset;
import '../page_refresh.dart';
import 'requestor_bottom_bar.dart';

/// The faculty and staff app's frame around its tabs (Objective 3.A,
/// Figma `170:2050`): the GSUhub header above, the floating bottom bar
/// below, the tab's page between.
///
/// The report form (3.C) opens over this rather than inside it — its frame
/// has no bottom bar — and the sign-in pages sit outside it altogether.
class RequestorShell extends ConsumerWidget {
  const RequestorShell({
    required this.location,
    required this.child,
    super.key,
  });

  /// The current location, for the bar's highlight and the back button.
  final String location;

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = switch (ref.watch(unreadNotificationCountProvider).value) {
      Success(:final value) => value,
      _ => 0,
    };
    final initials = switch (ref.watch(signedInProfileProvider).value) {
      Success(value: final user) => initialsOf(user.fullName),
      _ => null,
    };

    // The brightness the app drew in (lib/app.dart: the theme chosen in
    // Profile), so this theme and the colour tokens agree (2026-12-07).
    final mobileBrightness = Theme.of(context).brightness;

    final page = Scaffold(
      backgroundColor: AppColors.mobilePageBackground,
      extendBody: true,
      body: Column(
        children: [
          // The bell, with the unread count, and the avatar (2026-12-08,
          // after SmartMati): Notifications and Profile open over the tab,
          // so Back returns to it. Help is in Settings.
          BrandHeader(
            appType: 'Faculty',
            unreadCount: unread,
            onNotifications: () => context.push(RoutePaths.staffAlerts),
            userInitials: initials,
            onProfileTap: () => context.push(RoutePaths.staffProfile),
          ),
          const OfflineBanner(),
          Expanded(
            child: Semantics(
              container: true,
              child: PageRefreshFrame(
                child: QuickFadePages(fadeAll: false, child: child),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: RequestorBottomBar(location: location),
    );

    // Tabs are switched with `go`, which leaves nothing beneath them to go
    // back to. Back from another tab's own page returns Home, rather than
    // closing the app from wherever the person happened to be.
    final isOtherTab =
        location != RoutePaths.staffHome &&
        RequestorTab.values.any((tab) => tab.path == location);
    final scaffold = !isOtherTab
        ? page
        : PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) context.go(RoutePaths.staffHome);
            },
            child: page,
          );

    return Theme(data: buildMobileTheme(mobileBrightness), child: scaffold);
  }
}

/// The bottom padding a page inside [RequestorShell] needs so its last item
/// clears the floating bar.
double requestorBottomInset(BuildContext context) => mobileBottomInset(context);
