import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/geo/dorsu_campus.dart';
import '../../../core/routing/route_paths.dart';
import '../../damage_reports/data/models/damage_report.dart';
import '../../damage_reports/presentation/my_reports/widgets/report_pills.dart'
    show roomOf;
import '../../facilities/data/models/building.dart';
import 'report_map_providers.dart';
import 'widgets/campus_boundary_layer.dart';
import 'widgets/geo_tag_map.dart';
import 'widgets/map_key_card.dart';
import 'widgets/priority_pin.dart';
import 'widgets/report_pin_popup.dart';

/// Where a report says it is: its facility, then the requestor's own
/// words for the spot. The geo-tag is read together with these
/// (manuscript §2), never instead of them.
///
/// The form saves the spot as "Science Building, BIOLOGY LAB", building
/// first, so only the room part follows the building here: "Science
/// Building · BIOLOGY LAB", not the building twice (2026-12-19).
String placeOf(DamageReport report) {
  final parts = [
    if (report.facilityName case final name? when name.trim().isNotEmpty)
      name.trim(),
    ?roomOf(report),
  ];
  return parts.isEmpty ? 'No location details given' : parts.join(' · ');
}

/// Geo-tagged damage reports as pins on the campus map: the same
/// OpenStreetMap tiles the faculty and staff app shows a geo-tag on, one
/// pin per report, at the coordinates its phone gave at submission.
///
/// Every report in [reports] must carry coordinates. With [interactive]
/// off the map is a still preview: no panning, no controls.
///
/// [buildings] are the campus buildings the administrator pinned on the
/// Facilities page (2026-11-26), drawn under the reports' pins so a report
/// is read against the building it is in. Those without a pin are left
/// out.
///
/// Since 2026-12-08 the map opens on the DOrSU campus outline and stays on
/// it; each report's pin is coloured by its priority, with its letter,
/// hollow while the priority is unconfirmed; the key in the top-right
/// corner shows or hides pins by priority; and a pin opens a popup.
class ReportMap extends ConsumerStatefulWidget {
  const ReportMap({
    required this.reports,
    super.key,
    this.buildings = const [],
    this.selectedId,
    this.onSelect,
    this.interactive = true,
  });

  final List<DamageReport> reports;

  final List<Building> buildings;

  /// The report whose pin is drawn selected; the map moves to it when
  /// this changes.
  final String? selectedId;

  /// Called with the report whose pin was pressed.
  final ValueChanged<DamageReport>? onSelect;

  final bool interactive;

  /// Close enough to tell one building from the next.
  static const double _closeZoom = 17;

  @override
  ConsumerState<ReportMap> createState() => _ReportMapState();
}

class _ReportMapState extends ConsumerState<ReportMap> {
  final _controller = MapController();

  /// The report whose popup is open; null when none is.
  String? _popupId;

  static LatLng _pointOf(DamageReport report) =>
      LatLng(report.coordinates!.latitude, report.coordinates!.longitude);

  /// The buildings that have a pin.
  List<(Building, LatLng)> get _pinnedBuildings => [
    for (final building in widget.buildings)
      if (building.coordinates case final point?)
        (building, LatLng(point.latitude, point.longitude)),
  ];

  /// Everything on the map, reports first.
  List<LatLng> get _points => [
    for (final report in widget.reports) _pointOf(report),
    for (final (_, point) in _pinnedBuildings) point,
  ];

  /// The whole campus, and every pin the map can be moved to: the camera
  /// cannot leave the campus, so a pin far off it is not fitted.
  CameraFit get _fitAll => CameraFit.coordinates(
    coordinates: [
      ...dorsuMainCampusBoundary,
      for (final point in _points)
        if (campusCameraBounds.contains(point)) point,
    ],
    padding: MapKeyCard.fitPadding(
      _controller.camera.size,
      keyOpen: MapKeyCard.isOpen(
        ref.read(mapPinFilterProvider),
        _controller.camera.size,
      ),
    ),
    maxZoom: ReportMap._closeZoom,
  );

  @override
  void didUpdateWidget(ReportMap old) {
    super.didUpdateWidget(old);
    final selected = widget.selectedId;
    if (selected == null || selected == old.selectedId) return;
    for (final report in widget.reports) {
      if (report.id != selected) continue;
      _controller.move(
        _pointOf(report),
        math.max(_controller.camera.zoom, ReportMap._closeZoom),
      );
      return;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _showAll() => _controller.fitCamera(_fitAll);

  void _zoomBy(double steps) => _controller.move(
    _controller.camera.center,
    (_controller.camera.zoom + steps).clamp(campusMinZoom, campusMaxZoom),
  );

  void _pressed(DamageReport report) {
    widget.onSelect?.call(report);
    setState(() => _popupId = report.id);
  }

  void _closePopup() {
    if (_popupId != null) setState(() => _popupId = null);
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(mapPinFilterProvider);
    final selectedId = widget.selectedId;
    final shown = [
      for (final report in widget.reports)
        if (filter.shows(report)) report,
    ];
    // The selected pin is drawn last, over any pin it shares a spot with.
    final ordered = [
      for (final report in shown)
        if (report.id != selectedId) report,
      for (final report in shown)
        if (report.id == selectedId) report,
    ];
    final popup = widget.onSelect == null
        ? null
        : shown.where((report) => report.id == _popupId).firstOrNull;
    final outsideCampus = widget.reports
        .where((report) => !isInsideDorsuCampus(_pointOf(report)))
        .length;

    return LayoutBuilder(
      builder: (context, constraints) => Stack(
        fit: StackFit.expand,
        children: [
          FlutterMap(
            // A still preview cannot be panned to a new pin, so it is
            // rebuilt around them whenever they change.
            key: widget.interactive ? null : ValueKey(_points.join('|')),
            mapController: _controller,
            options: MapOptions(
              initialCenter: dorsuCampusCenter,
              initialZoom: ReportMap._closeZoom,
              initialCameraFit: campusCameraFit(
                padding: MapKeyCard.fitPadding(
                  constraints.biggest,
                  keyOpen: MapKeyCard.isOpen(filter, constraints.biggest),
                ),
              ),
              minZoom: campusMinZoom,
              maxZoom: campusMaxZoom,
              cameraConstraint: campusCameraConstraint,
              interactionOptions: InteractionOptions(
                flags: widget.interactive
                    ? InteractiveFlag.all & ~InteractiveFlag.rotate
                    : InteractiveFlag.none,
              ),
              onTap: (_, _) => _closePopup(),
            ),
            children: [
              ref.watch(mapTileLayerProvider),
              const CampusBoundaryLayer(),
              MarkerLayer(
                markers: [
                  // Under the reports' pins.
                  if (filter.buildings)
                    for (final (building, point) in _pinnedBuildings)
                      Marker(
                        point: point,
                        width: _BuildingPin.size,
                        height: _BuildingPin.size,
                        child: _BuildingPin(building: building),
                      ),
                  for (final report in ordered)
                    Marker(
                      point: _pointOf(report),
                      width: ReportMapPin.width,
                      height: ReportMapPin.height,
                      // The whole marker sits above its point, so the
                      // pin's tip, not its middle, marks the spot.
                      alignment: Alignment.topCenter,
                      child: ReportMapPin(
                        report: report,
                        selected: report.id == selectedId,
                        onTap: widget.onSelect == null
                            ? null
                            : () => _pressed(report),
                      ),
                    ),
                ],
              ),
              if (popup != null)
                ReportPinPopupLayer(
                  report: popup,
                  pinHeight: ReportMapPin.height,
                  onClose: _closePopup,
                  onOpen: () =>
                      context.go(RoutePaths.adminReportDetailFor(popup.id)),
                ),
              const OsmAttribution(),
            ],
          ),
          if (widget.interactive) ...[
            Positioned(
              top: 12,
              left: 12,
              child: _MapControls(
                onZoomIn: () => _zoomBy(1),
                onZoomOut: () => _zoomBy(-1),
                onShowAll: _showAll,
              ),
            ),
            Positioned(
              top: 12,
              right: 12,
              child: MapKeyCard(
                buildingMarker: const _BuildingGlyph(),
                outsideCampus: outsideCampus,
                openByDefault: MapKeyCard.opensOn(constraints.biggest),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A building's pin (2026-11-26): the building glyph on white, smaller
/// than a report's pin and never selected, so the reports stand out.
class _BuildingPin extends StatelessWidget {
  const _BuildingPin({required this.building});

  final Building building;

  static const double size = 28;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: building.name,
    child: Semantics(
      label: 'Building: ${building.name}',
      image: true,
      child: const _BuildingGlyph(),
    ),
  );
}

/// How a building's pin is drawn; the map's key shows it too.
class _BuildingGlyph extends StatelessWidget {
  const _BuildingGlyph();

  @override
  Widget build(BuildContext context) => Container(
    width: _BuildingPin.size,
    height: _BuildingPin.size,
    decoration: BoxDecoration(
      color: AppColors.surface,
      shape: BoxShape.circle,
      border: Border.all(color: AppColors.primary, width: 1.5),
      boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 3)],
    ),
    alignment: Alignment.center,
    child: Icon(Icons.apartment_rounded, size: 16, color: AppColors.primary),
  );
}

/// Zoom in, zoom out, and back to the whole campus: the map answers the mouse
/// wheel and a drag too, but not everyone has either.
class _MapControls extends StatelessWidget {
  const _MapControls({
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onShowAll,
  });

  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onShowAll;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.surface,
    elevation: 2,
    borderRadius: AppRadius.medium,
    clipBehavior: Clip.antiAlias,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Zoom in',
          onPressed: onZoomIn,
          icon: Icon(Icons.add_rounded, color: AppColors.textSecondary),
        ),
        SizedBox(width: 28, child: Divider(height: 1, color: AppColors.border)),
        IconButton(
          tooltip: 'Zoom out',
          onPressed: onZoomOut,
          icon: Icon(Icons.remove_rounded, color: AppColors.textSecondary),
        ),
        SizedBox(width: 28, child: Divider(height: 1, color: AppColors.border)),
        IconButton(
          tooltip: 'Show every pin',
          onPressed: onShowAll,
          icon: Icon(
            Icons.zoom_out_map_rounded,
            size: 20,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    ),
  );
}
