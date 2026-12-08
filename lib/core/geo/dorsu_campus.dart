import 'package:flutter_map/flutter_map.dart' show LatLngBounds;
import 'package:latlong2/latlong.dart';

/// The DOrSU main campus in Guang-guang, Dahican, Mati City, Davao
/// Oriental: the one outline every GSUhub map draws (the faculty app's
/// geo-tag preview and pin picker, and the console's campus map).
///
/// **Traced, not guessed.** The corners are the nodes of OpenStreetMap
/// way 169926966, "Davao Oriental State University" (amenity=university),
/// as it stood on 2026-12-08 —
/// https://www.openstreetmap.org/way/169926966. Every campus building
/// named on OpenStreetMap (the Administration Building, the faculties, the
/// Graduate School, the gymnasium, the hotel) falls inside it. OSM draws
/// the campus with five corners, so the outline is a coarse one: to
/// fine-tune it, move a corner below (each says which part of the campus
/// it is beside and which OSM node it came from), or add a point between
/// two corners. Keep the last point equal to the first.
///
/// Data © OpenStreetMap contributors, ODbL 1.0.
const List<LatLng> dorsuMainCampusBoundary = [
  // N corner – the tip beside the Faculty of Humanities, Social Sciences
  // and Communication (OSM node 1810842292).
  LatLng(6.9337788, 126.2544685),
  // W corner – past Civil Engineering and the BITM Building, on the
  // residential side (OSM node 1810842291).
  LatLng(6.9323724, 126.2526669),
  // SW bend – on the western edge, level with the Graduate School
  // (OSM node 13632897566).
  LatLng(6.9309169, 126.2537816),
  // S corner – below the Property and Supply Management Unit and the
  // DOrSU Hotel (OSM node 1810842289).
  LatLng(6.9294843, 126.2548789),
  // E corner – past the DOrSU Gymnasium and the parking areas
  // (OSM node 13681528056).
  LatLng(6.9309077, 126.2566827),
  // Back to the N corner, closing the outline.
  LatLng(6.9337788, 126.2544685),
];

/// The smallest box around [dorsuMainCampusBoundary].
final LatLngBounds dorsuCampusBounds = LatLngBounds.fromPoints(
  dorsuMainCampusBoundary,
);

/// The middle of [dorsuCampusBounds]: where a map opens when it has
/// nothing better to open on.
final LatLng dorsuCampusCenter = dorsuCampusBounds.center;

/// Whether [point] is inside [dorsuMainCampusBoundary] (ray casting).
///
/// **For display only:** which corner a map opens on, and how many report
/// pins fall off the campus map. It never decides whether a report may be
/// filed — a geo-tag from outside the campus is still a geo-tag.
bool isInsideDorsuCampus(LatLng point) {
  final y = point.latitude;
  final x = point.longitude;
  var inside = false;
  // The closing point repeats the first, so each pair is one edge.
  for (var i = 0; i < dorsuMainCampusBoundary.length - 1; i++) {
    final a = dorsuMainCampusBoundary[i];
    final b = dorsuMainCampusBoundary[i + 1];
    final crosses = (a.latitude > y) != (b.latitude > y);
    if (!crosses) continue;
    final edgeX =
        a.longitude +
        (y - a.latitude) *
            (b.longitude - a.longitude) /
            (b.latitude - a.latitude);
    if (x < edgeX) inside = !inside;
  }
  return inside;
}
