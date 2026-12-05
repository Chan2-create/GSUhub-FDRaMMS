import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';

/// The design's icon colours as the dark theme draws them (2026-12-02):
/// the icons were exported with the light theme's navy, slate and olive
/// baked in, which nearly vanish on the dark surfaces. Each maps to the
/// token it stands for; anything else (white on a coloured tile, the
/// status reds and greens) is left as drawn.
class _DarkSvgColors extends ColorMapper {
  const _DarkSvgColors();

  static const Map<int, int> _map = {
    0xFF00236F: 0xFF9DB4FF, // primary
    0xFF1A3A8F: 0xFF8FA8FF, // chart line
    0xFF0B1C30: 0xFFE6EAF2, // text primary
    0xFF444652: 0xFFB8C0D0, // labels
    0xFF464653: 0xFFB8C0D0,
    0xFF475569: 0xFFC1C8D6, // text secondary
    0xFF64748B: 0xFFA8B2C3, // text muted
    0xFF6B7280: 0xFFA8B2C3,
    0xFF757683: 0xFF939DB0, // icon muted
    0xFF745B00: 0xFFE3C35A, // olive
    0xFF745C00: 0xFFE3C35A,
  };

  @override
  Color substitute(
    String? id,
    String elementName,
    String attributeName,
    Color color,
  ) {
    final mapped = _map[color.toARGB32() | 0xFF000000];
    return mapped == null ? color : Color(mapped).withValues(alpha: color.a);
  }
}

/// What an icon's colours become in the current theme: nothing changes
/// in the light theme.
ColorMapper? get themedSvgColors =>
    AppColors.brightness == Brightness.dark ? const _DarkSvgColors() : null;
