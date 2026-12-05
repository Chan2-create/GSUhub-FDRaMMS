import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/constants/app_colors.dart';
import 'package:gsuhub/core/theme/shell_tokens.dart';
import 'package:gsuhub/shells/app_viewport.dart';
import 'package:material_ui/material_ui.dart';

/// The console frame's tokens (2026-12-04): written in on-screen pixels,
/// and readable on the navy canvas.
void main() {
  test('the tokens are divided by the scale the console is drawn at', () {
    expect(ShellMetrics.consoleScale, AppViewport.consoleScale);
    // 248 wide and 14px labels on screen, as specified.
    expect(
      ShellMetrics.sidebarWidth * AppViewport.consoleScale,
      closeTo(248, 1e-9),
    );
    expect(
      ShellText.item.fontSize! * AppViewport.consoleScale,
      closeTo(14, 1e-9),
    );
  });

  test('no frame text shows smaller than 13px', () {
    for (final style in [
      ShellText.brandName,
      ShellText.brandRole,
      ShellText.section,
      ShellText.item,
      ShellText.itemActive,
      ShellText.badge,
      ShellText.userName,
      ShellText.userRole,
      ShellText.avatar,
    ]) {
      expect(
        style.fontSize! * AppViewport.consoleScale,
        greaterThanOrEqualTo(13 - 1e-9),
      );
    }
  });

  group('contrast on the canvas', () {
    Color over(Color top, Color under) => Color.alphaBlend(top, under);
    double ratio(Color a, Color b) {
      final (x, y) = (a.computeLuminance(), b.computeLuminance());
      return (x > y ? x + 0.05 : y + 0.05) / (x > y ? y + 0.05 : x + 0.05);
    }

    const canvas = ShellColors.canvas;

    test('text is at least 4.5:1 (WCAG AA)', () {
      for (final (name, ink, under) in [
        ('label', ShellColors.label, canvas),
        ('label on hover', ShellColors.ink, over(ShellColors.hover, canvas)),
        ('active label', ShellColors.ink, over(ShellColors.active, canvas)),
        ('section', ShellColors.section, canvas),
        ('subtle', ShellColors.subtle, canvas),
        (
          'role on the user tile',
          ShellColors.subtle,
          over(ShellColors.raised, canvas),
        ),
      ]) {
        expect(
          ratio(over(ink, under), under),
          greaterThanOrEqualTo(4.5),
          reason: name,
        );
      }
    });

    test('the active icon and the focus ring are at least 3:1', () {
      final activeFill = over(ShellColors.activeHover, canvas);
      expect(
        ratio(ShellColors.activeIcon, activeFill),
        greaterThanOrEqualTo(3),
      );
      expect(ratio(ShellColors.focusRing, canvas), greaterThanOrEqualTo(3));
    });
  });

  // The sidebar's second pass follows the theme (2026-12-04): its type
  // keeps the 13px floor, and its colours read in both themes.
  test('no sidebar text shows smaller than 13px', () {
    for (final style in [
      SidebarText.brandName,
      SidebarText.section,
      SidebarText.item,
      SidebarText.itemActive,
      SidebarText.userName,
      SidebarText.userRole,
      SidebarText.hint,
      SidebarText.tag,
    ]) {
      expect(
        style.fontSize! * AppViewport.consoleScale,
        greaterThanOrEqualTo(13 - 1e-9),
      );
    }
  });

  for (final brightness in Brightness.values) {
    group('sidebar contrast, ${brightness.name}', () {
      Color over(Color top, Color under) => Color.alphaBlend(top, under);
      double ratio(Color a, Color b) {
        final (x, y) = (a.computeLuminance(), b.computeLuminance());
        return (x > y ? x + 0.05 : y + 0.05) / (x > y ? y + 0.05 : x + 0.05);
      }

      setUp(() => AppColors.brightness = brightness);
      tearDown(() => AppColors.brightness = Brightness.light);

      test('text is at least 4.5:1 (WCAG AA)', () {
        final canvas = SidebarColors.canvas;
        for (final (name, ink, under) in [
          ('label', SidebarColors.label, canvas),
          (
            'label on hover',
            SidebarColors.ink,
            over(SidebarColors.hover, canvas),
          ),
          (
            'active label',
            SidebarColors.activeInk,
            over(SidebarColors.activeHover, canvas),
          ),
          ('section', SidebarColors.section, canvas),
          ('subtle', SidebarColors.subtle, canvas),
          ('brand', SidebarColors.ink, canvas),
          (
            'role on the user tile',
            SidebarColors.subtle,
            over(SidebarColors.raised, canvas),
          ),
          (
            'search hint',
            SidebarColors.subtle,
            over(SidebarColors.field, canvas),
          ),
          (
            '"New" tag',
            SidebarColors.tagInk,
            over(SidebarColors.tagFill, canvas),
          ),
          ('count', SidebarColors.badgeInk, SidebarColors.badgeFill),
        ]) {
          expect(
            ratio(over(ink, under), under),
            greaterThanOrEqualTo(4.5),
            reason: name,
          );
        }
      });

      test('icons, the active icon and the focus ring are at least 3:1', () {
        final canvas = SidebarColors.canvas;
        expect(ratio(SidebarColors.icon, canvas), greaterThanOrEqualTo(3));
        expect(
          ratio(SidebarColors.activeInk, over(SidebarColors.active, canvas)),
          greaterThanOrEqualTo(3),
        );
        expect(ratio(SidebarColors.focusRing, canvas), greaterThanOrEqualTo(3));
        expect(
          ratio(SidebarColors.subtle, SidebarColors.handleFill),
          greaterThanOrEqualTo(3),
          reason: 'the handle chevron',
        );
      });
    });
  }
}
