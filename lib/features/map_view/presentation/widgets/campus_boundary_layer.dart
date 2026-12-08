import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/geo/dorsu_campus.dart';
import '../../../../core/theme/brand_colors.dart';

/// The DOrSU campus outline on a map (2026-12-08): a faint navy wash
/// inside, a clear navy edge. The same layer on the faculty app's geo-tag
/// preview and pin picker and on the console's campus map; the outline
/// itself is [dorsuMainCampusBoundary], defined once.
///
/// Drawn over the tiles and under every pin. It ignores the pointer, so a
/// tap on the campus reaches the map.
class CampusBoundaryLayer extends StatelessWidget {
  const CampusBoundaryLayer({super.key});

  /// About 8% of the navy: the campus reads as one place without hiding
  /// the streets and buildings under it.
  static final Color fill = BrandColors.navy800.withValues(alpha: 0.08);
  static const Color edge = BrandColors.navy800;
  static const double edgeWidth = 2.5;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: PolygonLayer(
      polygons: [
        Polygon(
          points: dorsuMainCampusBoundary,
          color: fill,
          borderColor: edge,
          borderStrokeWidth: edgeWidth,
        ),
      ],
    ),
  );
}

/// How far past the campus edge a map's centre may go, in degrees (about
/// 220 m): enough that the edge of the campus is never pinned to the edge
/// of the screen.
const double _campusMargin = 0.002;

/// The campus bounds with [_campusMargin] around them: where a campus
/// map's centre may go.
final LatLngBounds campusCameraBounds = LatLngBounds(
  LatLng(
    dorsuCampusBounds.south - _campusMargin,
    dorsuCampusBounds.west - _campusMargin,
  ),
  LatLng(
    dorsuCampusBounds.north + _campusMargin,
    dorsuCampusBounds.east + _campusMargin,
  ),
);

/// Keeps a map on the campus: its centre stays inside [campusCameraBounds].
/// flutter_map 8 has no "bounds" constraint; containCenter is the one that
/// still lets the campus edge sit away from the screen's edge.
final CameraConstraint campusCameraConstraint = CameraConstraint.containCenter(
  bounds: campusCameraBounds,
);

/// Zoomed out no further than this, the campus still fills a good part of
/// a phone screen (about 200 of 360 px) — not a speck in a province.
const double campusMinZoom = 16;

/// OpenStreetMap's tiles stop here.
const double campusMaxZoom = 19;

/// The whole campus in view, with [padding] around it.
CameraFit campusCameraFit({EdgeInsets padding = const EdgeInsets.all(24)}) =>
    CameraFit.bounds(
      bounds: dorsuCampusBounds,
      padding: padding,
      maxZoom: campusMaxZoom,
    );
