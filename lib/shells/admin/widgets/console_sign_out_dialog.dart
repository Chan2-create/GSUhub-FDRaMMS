import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/brand_colors.dart';
import '../../../core/widgets/brand/brand_modal.dart';

/// The console's "Log out of GSUhub?" (2026-12-05), drawn as the sign-in
/// page's "Login successful" is, so the administrator comes in and goes
/// out through the same door. The phone keeps its own [confirmSignOut].
///
/// True when the administrator confirms; false when they cancel, press
/// Escape or click outside.
Future<bool> confirmConsoleSignOut(BuildContext context) async =>
    await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: BrandColors.navy950.withValues(alpha: 0.54),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (context, _, _) =>
          Theme(data: AppTheme.public(), child: const _ConsoleSignOutModal()),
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
    ) ??
    false;

class _ConsoleSignOutModal extends StatelessWidget {
  const _ConsoleSignOutModal();

  @override
  Widget build(BuildContext context) => BrandModal(
    tone: BrandModalTone.neutral,
    statusIcon: BrandModal.exitIcon,
    eyebrow: 'END SESSION',
    title: 'Log out of GSUhub?',
    message: 'You will need to sign in again to come back.',
    actions: [
      TextButton(
        // Enter on opening keeps the session; logging out takes a choice.
        autofocus: true,
        style: BrandModal.secondaryStyle(),
        onPressed: () => Navigator.of(context).pop(false),
        child: const Text('Cancel'),
      ),
      FilledButton(
        style: BrandModal.primaryStyle(),
        onPressed: () => Navigator.of(context).pop(true),
        child: const Text('Logout'),
      ),
    ],
  );
}
