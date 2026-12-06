import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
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
       onProfileTap = null,
       userInitials = null;

  /// "Faculty" or "Utility": shown below the logo in full mode.
  final String appType;

  /// Unread notification count for the bell badge (full mode).
  final int unreadCount;

  /// Callback when Help button is tapped (full mode, Faculty app).
  final VoidCallback? onHelp;

  /// Callback when profile avatar is tapped (full mode, Utility app).
  final VoidCallback? onProfileTap;

  /// User's initials for the avatar (full mode, Utility app). If null,
  /// a skeleton is shown while loading.
  final String? userInitials;

  /// True for compact mode (inner pages).
  final bool _isCompact;

  /// Page title in compact mode.
  final String? _title;

  /// Back button callback in compact mode.
  final VoidCallback? _onBack;

  /// The header's height in full mode: logo area plus safe area.
  static const double fullHeight = 76 + 12;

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
          clipper: _CurvedHeaderClipper(
            radius: MobileTokens.headerCurveRadius,
          ),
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
                      SizedBox(
                        width: 100,
                        height: 36,
                        child: Image.asset(
                          'assets/images/gsuhub_logo.png',
                          fit: BoxFit.contain,
                          semanticLabel: 'GSUhub',
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        appType,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w500,
                        ) ?? const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                // Right-side actions: Help or Profile
                if (onHelp != null)
                  Tooltip(
                    message: 'Help',
                    child: IconButton(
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
                    child: GestureDetector(
                      onTap: onProfileTap,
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
                          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: AppColors.indigo800,
                            fontWeight: FontWeight.bold,
                          ) ?? TextStyle(
                            color: AppColors.indigo800,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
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
class _CompactHeader extends StatelessWidget {
  const _CompactHeader({
    required this.title,
    required this.onBack,
  });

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
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ) ?? const TextStyle(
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
      ..quadraticBezierTo(size.width, size.height, size.width, size.height - radius)
      ..lineTo(size.width, 0)
      ..close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) {
    return oldClipper is! _CurvedHeaderClipper || oldClipper.radius != radius;
  }
}
