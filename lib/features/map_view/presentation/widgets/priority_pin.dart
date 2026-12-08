import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/enums/priority_level.dart';
import '../../../../core/theme/brand_colors.dart';
import '../../../damage_reports/data/models/damage_report.dart';
import '../report_map.dart' show placeOf;

/// A priority's pin colour on the campus map (2026-12-08). Never the only
/// sign of the priority: each pin also carries its letter, and the key
/// names each colour.
Color priorityPinColor(PriorityLevel level) => switch (level) {
  PriorityLevel.critical => AppColors.priorityPinCritical,
  PriorityLevel.high => AppColors.priorityPinHigh,
  PriorityLevel.medium => AppColors.priorityPinMedium,
  PriorityLevel.low => AppColors.priorityPinLow,
};

/// C, H, M or L: the priority on the pin itself, for anyone who cannot
/// tell the colours apart.
String priorityPinLetter(PriorityLevel level) => level.name[0].toUpperCase();

/// The letter's colour on a filled pin: white or the darkest ink,
/// whichever stands out more against [fill]. Amber, orange and green take
/// the dark ink; red takes white.
Color priorityPinInk(Color fill) {
  double contrast(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
  }

  const light = BrandColors.white;
  const dark = BrandColors.ink900;
  return contrast(fill, light) >= contrast(fill, dark) ? light : dark;
}

/// A priority as words: "High", or "High (unconfirmed)" while the
/// administrator has not yet confirmed it.
String priorityPinLabel(PriorityLevel level, {required bool confirmed}) =>
    confirmed ? level.title : '${level.title} (unconfirmed)';

/// The round head of a pin: the priority's colour with its letter, or —
/// while the priority is unconfirmed — hollow: white inside a ring of the
/// colour, the letter in dark ink.
class PriorityPinHead extends StatelessWidget {
  const PriorityPinHead({
    required this.level,
    required this.confirmed,
    required this.size,
    super.key,
    this.halo = BrandColors.white,
    this.haloWidth = 2,
  });

  final PriorityLevel level;
  final bool confirmed;
  final double size;

  /// The edge around the head: white, so a pin reads on any tile; gold on
  /// the selected pin.
  final Color halo;
  final double haloWidth;

  /// On the coloured disc, so a test can read the colour drawn.
  static const Key discKey = ValueKey('priority-pin-disc');

  @override
  Widget build(BuildContext context) {
    final color = priorityPinColor(level);
    final ink = confirmed ? priorityPinInk(color) : BrandColors.ink900;
    final ring = math.max(2.5, size * 0.12);
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(haloWidth),
      decoration: BoxDecoration(
        color: halo,
        shape: BoxShape.circle,
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 3,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Container(
        key: discKey,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: confirmed ? color : BrandColors.white,
          shape: BoxShape.circle,
          border: confirmed ? null : Border.all(color: color, width: ring),
        ),
        child: ExcludeSemantics(
          child: Text(
            priorityPinLetter(level),
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              color: ink,
              fontSize: size * 0.42,
              height: 1,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

/// One report's pin on the console's campus map (2026-12-08): coloured by
/// the report's [DamageReport.effectivePriority] with its letter, hollow
/// while that priority is unconfirmed, and larger with a gold edge when
/// selected. Its tip marks the report's point: place it with
/// `Alignment.topCenter`, so the whole marker sits above the point.
///
/// At least 48 px wide and tall, so it is easy to press.
class ReportMapPin extends StatelessWidget {
  const ReportMapPin({
    required this.report,
    required this.selected,
    super.key,
    this.onTap,
  });

  final DamageReport report;
  final bool selected;
  final VoidCallback? onTap;

  static const double width = 48;
  static const double height = 58;

  /// The words a pin's tooltip shows: what and where.
  static String tooltipOf(DamageReport report) =>
      '${report.title}, ${placeOf(report)}';

  @override
  Widget build(BuildContext context) {
    final level = report.effectivePriority;
    final confirmed = report.isPriorityConfirmed;
    final color = priorityPinColor(level);
    final head = selected ? 40.0 : 32.0;
    final tail = selected ? 16.0 : 13.0;

    final drawn = SizedBox(
      width: width,
      height: height,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          // The tail: a diamond whose lowest corner is the point.
          Positioned(
            bottom: tail * 0.21,
            child: Transform.rotate(
              angle: math.pi / 4,
              child: Container(
                width: tail,
                height: tail,
                decoration: BoxDecoration(
                  color: confirmed ? color : BrandColors.white,
                  border: Border.all(
                    color: confirmed
                        ? (selected ? BrandColors.gold500 : BrandColors.white)
                        : color,
                    width: 2,
                  ),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: tail * 0.85,
            child: PriorityPinHead(
              level: level,
              confirmed: confirmed,
              size: head,
              halo: selected ? BrandColors.gold500 : BrandColors.white,
              haloWidth: selected ? 3.5 : 2,
            ),
          ),
        ],
      ),
    );

    final label =
        '${tooltipOf(report)}. Priority: '
        '${priorityPinLabel(level, confirmed: confirmed)}';
    if (onTap == null) {
      return Semantics(label: label, image: true, child: drawn);
    }
    return Tooltip(
      message: tooltipOf(report),
      child: Semantics(
        button: true,
        selected: selected,
        label: 'Report on the map: $label',
        excludeSemantics: true,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            customBorder: const CircleBorder(),
            mouseCursor: SystemMouseCursors.click,
            child: drawn,
          ),
        ),
      ),
    );
  }
}

/// The pin's head alone, small, for the map's key and the pin's popup.
class PriorityPinDot extends StatelessWidget {
  const PriorityPinDot({
    required this.level,
    super.key,
    this.confirmed = true,
    this.size = 22,
  });

  final PriorityLevel level;
  final bool confirmed;
  final double size;

  @override
  Widget build(BuildContext context) => PriorityPinHead(
    level: level,
    confirmed: confirmed,
    size: size,
    haloWidth: 1.5,
  );
}
