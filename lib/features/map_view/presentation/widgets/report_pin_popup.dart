import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/theme/dashboard_tokens.dart';
import '../../../../core/utils/display_id.dart';
import '../../../../core/widgets/motion.dart';
import '../../../damage_reports/data/models/damage_report.dart';
import 'priority_pin.dart';

/// The little card a report's pin opens on the campus map (2026-12-08):
/// the report's number and title, its priority (with "(unconfirmed)"
/// until the administrator confirms it), its coordinates to six decimals,
/// and **Open report**. Closed by its ✕, by Esc, or by a tap on the map.
///
/// Drawn inside the map by [ReportPinPopupLayer], so it moves with the
/// map; built from the map's own layers rather than a popup package.
class ReportPinPopup extends StatelessWidget {
  const ReportPinPopup({
    required this.report,
    required this.onClose,
    required this.onOpen,
    super.key,
  });

  final DamageReport report;
  final VoidCallback onClose;
  final VoidCallback onOpen;

  static const double width = 272;

  /// "6.931645, 126.254669".
  static String coordinatesOf(DamageReport report) {
    final point = report.coordinates!;
    return '${point.latitude.toStringAsFixed(6)}, '
        '${point.longitude.toStringAsFixed(6)}';
  }

  @override
  Widget build(BuildContext context) {
    final level = report.effectivePriority;
    final confirmed = report.isPriorityConfirmed;
    final priority = priorityPinLabel(level, confirmed: confirmed);

    final card = Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 4, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    DisplayId.report(report.id),
                    style: AppType.label.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: onClose,
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  icon: Icon(
                    Icons.close_rounded,
                    size: 20,
                    color: AppColors.textSecondary,
                    semanticLabel: 'Close',
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Text(
                report.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppType.title.copyWith(color: AppColors.textPrimary),
              ),
            ),
            const SizedBox(height: 8),
            Semantics(
              label: 'Priority: $priority',
              excludeSemantics: true,
              child: Row(
                children: [
                  PriorityPinDot(level: level, confirmed: confirmed, size: 20),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Priority: $priority',
                      style: AppType.bodySmall.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Semantics(
              label: 'Coordinates: ${coordinatesOf(report)}',
              excludeSemantics: true,
              child: Row(
                children: [
                  Icon(
                    Icons.place_outlined,
                    size: 18,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      coordinatesOf(report),
                      style: AppType.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            TextButton.icon(
              onPressed: onOpen,
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 48),
                foregroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(horizontal: 4),
              ),
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.arrow_forward_rounded, size: 18),
              label: const Text('Open report'),
            ),
          ],
        ),
      ),
    );

    return Focus(
      autofocus: true,
      onKeyEvent: (_, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.escape) {
          onClose();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Semantics(
        container: true,
        label: 'Report ${DisplayId.report(report.id)} on the map',
        explicitChildNodes: true,
        // A press anywhere on the card stays on the card: it neither
        // closes it nor reaches the map underneath.
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {},
          child: SizedBox(
            width: width,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: motionDuration(context, AppMotion.fast),
              curve: AppMotion.enter,
              builder: (context, t, child) => Opacity(
                opacity: t,
                child: Transform.translate(
                  offset: Offset(0, 6 * (1 - t)),
                  child: child,
                ),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                  boxShadow: DashShadows.overlay,
                ),
                child: card,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// [ReportPinPopup] as a layer of the map, over [report]'s pin.
///
/// Above the pin when there is room, below it when the pin is near the
/// top of the map, and moved sideways near the left and right edges — so
/// the card, its ✕ and Open report are never cut off by the map's frame.
/// Placed again as the map moves.
class ReportPinPopupLayer extends StatelessWidget {
  const ReportPinPopupLayer({
    required this.report,
    required this.pinHeight,
    required this.onClose,
    required this.onOpen,
    super.key,
  });

  final DamageReport report;

  /// The pin's height: the card keeps clear of it.
  final double pinHeight;
  final VoidCallback onClose;
  final VoidCallback onOpen;

  /// About the card's height with a two-line title: what "room above"
  /// means.
  static const double _cardHeight = 230;

  /// The most the card moves sideways to stay inside the map.
  static const double _maxShift = 240;

  static const double _edge = 8;

  @override
  Widget build(BuildContext context) {
    final camera = MapCamera.of(context);
    final coordinates = report.coordinates!;
    final point = LatLng(coordinates.latitude, coordinates.longitude);
    final onScreen = camera.latLngToScreenOffset(point);
    final above = onScreen.dy - pinHeight - _cardHeight >= _edge;

    // Sideways, so the card's edges stay [_edge] inside the map.
    const half = ReportPinPopup.width / 2;
    final left = onScreen.dx - half;
    final right = onScreen.dx + half;
    final shift = left < _edge
        ? _edge - left
        : right > camera.size.width - _edge
        ? camera.size.width - _edge - right
        : 0.0;
    final clamped = shift.clamp(-_maxShift, _maxShift);

    const boxWidth = ReportPinPopup.width + 2 * _maxShift;
    final boxHeight = _cardHeight + pinHeight + 120;
    final card = ReportPinPopup(
      report: report,
      onClose: onClose,
      onOpen: onOpen,
    );

    return MarkerLayer(
      markers: [
        Marker(
          key: const ValueKey('report-pin-popup'),
          point: point,
          width: boxWidth,
          height: boxHeight,
          // Above: the box sits over the point. Below: under it.
          alignment: above ? Alignment.topCenter : Alignment.bottomCenter,
          child: Stack(
            children: [
              Positioned(
                left: _maxShift + clamped,
                width: ReportPinPopup.width,
                top: above ? null : 8,
                bottom: above ? pinHeight + 4 : null,
                child: card,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
