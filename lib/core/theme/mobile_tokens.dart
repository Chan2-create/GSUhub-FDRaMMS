/// Mobile-specific tokens: spacing, sizing, radii for bottom bar, header,
/// and safe-area padding. Never edit [shell_tokens.dart]; add values here.
abstract final class MobileTokens {
  /// The floating bottom bar's height with its content and safe-area inset.
  static const double bottomBarHeight = 80.0;

  /// The bottom bar's safe-area padding when nested inside a Scaffold
  /// (above the system nav buttons).
  static const double bottomBarSafeAreaBottom = 16.0;

  /// The header's top-right corner radius where it curves into the mobile
  /// notch (Figure 23). The left side is straight; a 390-wide phone centered
  /// on a 414px screen leaves room for a notification icon in its safe area.
  static const double headerCurveRadius = 24.0;

  /// Screen padding: left and right on the page (§23). No top (the header
  /// sits flush); bottom is handled by [requestorBottomInset] and
  /// [personnelBottomInset] inside the shell.
  static const double screenPaddingHorizontal = 12.0;

  /// The vertical gap between sections on a Home screen (Cards for Faculty,
  /// Dashboard Cards for Personnel).
  static const double sectionGap = 16.0;

  /// A card's internal padding (symmetric on mobile, matching the redesign).
  static const double cardPadding = 16.0;

  /// The status indicator dot on a card or tile.
  static const double statusDotSize = 8.0;

  /// A button's minimum width on mobile (narrower than desktop to fit the
  /// screen, but wide enough to be tappable).
  static const double buttonMinWidth = 48.0;

  /// A button's minimum height on mobile, to meet the 48-px tap target.
  static const double buttonMinHeight = 48.0;
}
