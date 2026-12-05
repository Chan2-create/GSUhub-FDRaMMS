import 'package:flutter/foundation.dart';

/// Which of the two designs the shared tokens take (2026-12-05).
///
/// The web build is the admin console and its sign-in page, redesigned in
/// `feature/console-redesign` (navy and slate, Plus Jakarta Sans). The
/// phone apps keep the design system of the `feature/redesign` work
/// (indigo, Poppins and Public Sans, dark mode). The two were drawn at the
/// same time over the same tokens ([AppColors], [AppTextStyles] and the
/// app theme), so where they disagree each token asks this which to give.
///
/// Tokens that must stay `const` use [kIsWeb] directly.
abstract final class WebLook {
  /// Set in tests to draw one design or the other; null in the apps.
  static bool? debugOverride;

  /// True for the web console's design.
  static bool get on => debugOverride ?? kIsWeb;
}
