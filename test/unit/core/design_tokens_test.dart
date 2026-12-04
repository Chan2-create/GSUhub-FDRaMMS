import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/constants/app_colors.dart';
import 'package:gsuhub/core/constants/damage_categories.dart';
import 'package:gsuhub/core/widgets/category_chip.dart';

/// The redesign's colour tokens read at WCAG AA in both themes
/// (2026-12-05): text at 4.5:1 on what it sits on, and the outline that
/// marks out a field at 3:1, as WCAG 1.4.11 asks of a control's edge.
void main() {
  double luminance(Color c) {
    double channel(double v) => v <= 0.03928
        ? v / 12.92
        : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
    return 0.2126 * channel(c.r) +
        0.7152 * channel(c.g) +
        0.0722 * channel(c.b);
  }

  double contrast(Color a, Color b) {
    final (la, lb) = (luminance(a), luminance(b));
    final (hi, lo) = la > lb ? (la, lb) : (lb, la);
    return (hi + 0.05) / (lo + 0.05);
  }

  tearDown(() => AppColors.brightness = Brightness.light);

  for (final brightness in Brightness.values) {
    group('${brightness.name}:', () {
      setUp(() => AppColors.brightness = brightness);

      test('each semantic colour reads on its own fill and on a card', () {
        final pairs = {
          'success': (AppColors.success, AppColors.successFill),
          'warning': (AppColors.warning, AppColors.warningFill),
          'danger': (AppColors.danger, AppColors.dangerFill),
          'info': (AppColors.info, AppColors.infoFill),
        };
        for (final MapEntry(key: name, value: (ink, fill)) in pairs.entries) {
          expect(
            contrast(ink, fill),
            greaterThanOrEqualTo(4.5),
            reason: '$name on its fill',
          );
          expect(
            contrast(ink, AppColors.surface),
            greaterThanOrEqualTo(4.5),
            reason: '$name on a card',
          );
        }
      });

      test('every damage type reads on its own chip', () {
        for (final category in DamageCategory.values) {
          final colors = CategoryChip.colorsOf(category);
          expect(
            contrast(colors.foreground, colors.background),
            greaterThanOrEqualTo(4.5),
            reason: category.name,
          );
        }
      });

      test('a filled button\'s label reads on it', () {
        expect(
          contrast(AppColors.onPrimary, AppColors.primaryFill),
          greaterThanOrEqualTo(4.5),
        );
      });

      test('links and gold text read on the page and on cards', () {
        for (final paper in [AppColors.surface, AppColors.pageBackground]) {
          expect(contrast(AppColors.primary, paper), greaterThanOrEqualTo(4.5));
          expect(
            contrast(AppColors.accentGoldInk, paper),
            greaterThanOrEqualTo(4.5),
          );
        }
        expect(
          contrast(AppColors.primary, AppColors.primaryTint),
          greaterThanOrEqualTo(4.5),
          reason: 'a selected row or tab',
        );
      });

      test('the sidebar\'s text reads on it, selected or not', () {
        for (final paper in [
          AppColors.sidebarSurface,
          AppColors.sidebarSurfaceDeep,
          AppColors.sidebarHover,
        ]) {
          expect(contrast(AppColors.sidebarInk, paper), greaterThan(4.5));
          expect(contrast(AppColors.sidebarMuted, paper), greaterThan(4.5));
        }
        expect(
          contrast(AppColors.accentGold, AppColors.sidebarSelected),
          greaterThanOrEqualTo(4.5),
          reason: 'the open page, gold on its highlight',
        );
      });

      test('a field\'s outline stands out at 3:1', () {
        for (final paper in [AppColors.surface, AppColors.pageBackground]) {
          expect(
            contrast(AppColors.inputOutline, paper),
            greaterThanOrEqualTo(3),
          );
        }
      });
    });
  }
}
