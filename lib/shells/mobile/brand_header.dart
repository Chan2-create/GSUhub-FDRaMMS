import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/theme/mobile_tokens.dart';

/// The brand curved header for mobile apps (Objective 7, Phase 2): navy
/// background with rounded bottom corners, the GSUhub logo and app type
/// (Faculty/Utility) on the left, Help or Profile on the right.
///
/// Can render in two modes:
/// - Full mode: branding, Help or Profile with unread count badge
/// - Compact mode: back button, page title (for inner pages)
class BrandHeader extends ConsumerWidget {
  /// Full-featured header with branding and actions.
  const BrandHeader({
    required this.appType,
    this.unreadCount = 0,
    this.onHelp,
    this.onNotifications,
    this.onProfileTap,
    this.userInitials,
    super.key,
  }) : _isCompact = false,
       _title = null,
       _onBack = null;

  /// Compact header for inner pages: back button and title only.
  const BrandHeader.compact({
    required String title,
    required VoidCallback onBack,
    super.key,
  }) : _isCompact = true,
       _title = title,
       _onBack = onBack,
       appType = '',
       unreadCount = 0,
       onHelp = null,
       onNotifications = null,
       onProfileTap = null,
       userInitials = null;

  /// "Faculty" or "Utility": shown below the logo in full mode.
  final String appType;

  /// Unread notification count for the bell badge (full mode).
  final int unreadCount;

  /// Callback when Help button is tapped (full mode). Neither app shows
  /// it since 2026-12-08: the faculty app's Help is in Settings.
  final VoidCallback? onHelp;

  /// Opens the notifications from the bell (full mode; both phone apps
  /// since 2026-12-08). No bell when null (2026-12-07).
  final VoidCallback? onNotifications;

  /// Callback when profile avatar is tapped (full mode, both apps).
  final VoidCallback? onProfileTap;

  /// User's initials for the avatar (full mode). If null,
  /// a skeleton is shown while loading.
  final String? userInitials;

  /// True for compact mode (inner pages).
  final bool _isCompact;

  /// Page title in compact mode.
  final String? _title;

  /// Back button callback in compact mode.
  final VoidCallback? _onBack;

  /// The header's height in full mode, above the safe area: 12 above,
  /// the logo on its plate (42), 6, the app type (16), and 20 below
  /// (2026-12-08: the larger logo).
  static const double fullHeight = 12 + 42 + 6 + 16 + 20;

  /// The Help button (the faculty app), for tests and the tour: the
  /// same key the header before this one gave it.
  static const Key helpKey = ValueKey('mobile-header-help');

  /// The avatar that opens Profile (both phone apps since 2026-12-08).
  static const Key profileKey = ValueKey('mobile-header-profile');

  /// The header's height in compact mode.
  static const double compactHeight = 56 + 12;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (_isCompact) {
      return _CompactHeader(title: _title!, onBack: _onBack!);
    }

    return Container(
      color: AppColors.mobilePageBackground,
      child: SafeArea(
        bottom: false,
        child: ClipPath(
          clipper: _CurvedHeaderClipper(radius: MobileTokens.headerCurveRadius),
          child: Container(
            color: AppColors.indigo800,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            child: Row(
              children: [
                // Logo and app type
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const _LogoMark(),
                      const SizedBox(height: 6),
                      Text(
                        appType,
                        style:
                            Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w500,
                            ) ??
                            const TextStyle(color: Colors.white, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                // Right-side actions: the bell (Utility), then Help or
                // Profile.
                if (onNotifications != null)
                  _Bell(count: unreadCount, onPressed: onNotifications!),
                if (onHelp != null)
                  Tooltip(
                    message: 'Help',
                    child: IconButton(
                      key: helpKey,
                      onPressed: onHelp,
                      icon: const Icon(
                        Icons.help_outline_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                  )
                else if (onProfileTap != null)
                  Tooltip(
                    message: 'Profile',
                    // A button of 48 for the thumb and the screen reader,
                    // around the 40 avatar (2026-12-08).
                    child: Semantics(
                      button: true,
                      label: 'Profile',
                      excludeSemantics: true,
                      child: InkResponse(
                        key: profileKey,
                        onTap: onProfileTap,
                        radius: 26,
                        child: SizedBox.square(
                          dimension: 48,
                          child: Center(
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white,
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                userInitials ?? '•',
                                style:
                                    Theme.of(context).textTheme.labelLarge
                                        ?.copyWith(
                                          color: AppColors.indigo800,
                                          fontWeight: FontWeight.bold,
                                        ) ??
                                    TextStyle(
                                      color: AppColors.indigo800,
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                        ),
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

/// Compact header for inner pages: back button, title, no curve.
/// The Utility app's bell, with the unread count (2026-12-07). The
/// redesign had dropped it, leaving the notifications reachable only from
/// a push notification. As the header before it: "Notifications", or
/// "Notifications, 3 unread", and it opens the Notifications page.
class _Bell extends StatelessWidget {
  const _Bell({required this.count, required this.onPressed});

  final int count;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: IconButton(
      tooltip: count > 0 ? 'Notifications, $count unread' : 'Notifications',
      onPressed: onPressed,
      icon: Badge(
        isLabelVisible: count > 0,
        label: Text(count > 99 ? '99+' : '$count'),
        backgroundColor: AppColors.notificationBadge,
        textColor: Colors.white,
        child: Icon(
          count > 0
              ? Icons.notifications_rounded
              : Icons.notifications_none_rounded,
          color: Colors.white,
          size: 26,
        ),
      ),
    ),
  );
}

/// The GSUhub mark at a readable size, on a light plate (2026-12-07).
///
/// The PNG is a 500-pixel square whose mark fills only 423 × 141 of it
/// (from x 42, y 172), so fitting the whole file into the header left the
/// mark about 30 × 10. It is cropped to the mark here instead. The plate
/// keeps the navy "GSU" readable on the navy header, as the console's
/// header and the report form's do.
class _LogoMark extends StatelessWidget {
  const _LogoMark();

  static const double _file = 500;
  static const double _left = 42;
  static const double _top = 172;
  static const double _width = 423;
  static const double _height = 141;

  /// The mark's drawn height; its width follows (96).
  static const double height = 32;

  @override
  Widget build(BuildContext context) {
    const scale = height / _height;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: const BoxDecoration(
        color: AppColors.neutral50,
        borderRadius: AppRadius.medium,
      ),
      child: ClipRect(
        child: Align(
          // Where the mark sits in the file, as Align counts it: −1 is
          // flush left (top), 1 flush right (bottom).
          alignment: const Alignment(
            2 * _left / (_file - _width) - 1,
            2 * _top / (_file - _height) - 1,
          ),
          widthFactor: _width / _file,
          heightFactor: _height / _file,
          child: Image.asset(
            'assets/images/gsuhub_logo.png',
            width: _file * scale,
            height: _file * scale,
            fit: BoxFit.fill,
            // Decoded at about the size drawn, not 500 pixels.
            cacheWidth: (_file * scale * 3).round(),
            semanticLabel: 'GSUhub',
          ),
        ),
      ),
    );
  }
}

class _CompactHeader extends StatelessWidget {
  const _CompactHeader({required this.title, required this.onBack});

  final String title;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Container(
    color: AppColors.mobilePageBackground,
    child: SafeArea(
      bottom: false,
      child: Container(
        color: AppColors.indigo800,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        height: 56,
        child: Row(
          children: [
            IconButton(
              onPressed: onBack,
              icon: const Icon(Icons.arrow_back_rounded),
              color: Colors.white,
            ),
            Expanded(
              child: Text(
                title,
                style:
                    Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ) ??
                    const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Clips the bottom corners of the header to create a curve.
class _CurvedHeaderClipper extends CustomClipper<Path> {
  _CurvedHeaderClipper({required this.radius});

  final double radius;

  @override
  Path getClip(Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(0, size.height - radius)
      ..quadraticBezierTo(0, size.height, radius, size.height)
      ..lineTo(size.width - radius, size.height)
      ..quadraticBezierTo(
        size.width,
        size.height,
        size.width,
        size.height - radius,
      )
      ..lineTo(size.width, 0)
      ..close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) {
    return oldClipper is! _CurvedHeaderClipper || oldClipper.radius != radius;
  }
}
