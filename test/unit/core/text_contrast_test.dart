import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/constants/app_colors.dart';

/// Every grey the console sets text in reads at WCAG AA (4.5:1) on the
/// backgrounds it is set on (2026-12-01).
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

  final texts = {
    'textPrimary': AppColors.textPrimary,
    'textSecondary': AppColors.textSecondary,
    'textMuted': AppColors.textMuted,
    'textFaint': AppColors.textFaint,
  };
  final backgrounds = {
    'surface': AppColors.surface,
    'surfaceMuted': AppColors.surfaceMuted,
  };

  for (final MapEntry(key: text, value: ink) in texts.entries) {
    for (final MapEntry(key: background, value: paper) in backgrounds.entries) {
      test('$text on $background is at least 4.5:1', () {
        expect(contrast(ink, paper), greaterThanOrEqualTo(4.5));
      });
    }
  }
}
