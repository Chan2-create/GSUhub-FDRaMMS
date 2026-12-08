import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/geo/dorsu_campus.dart';
import 'package:latlong2/latlong.dart';

/// The one campus outline both apps draw (2026-12-08), traced from
/// OpenStreetMap way 169926966.
void main() {
  test('the outline is closed: its last point is its first', () {
    expect(dorsuMainCampusBoundary.length, greaterThanOrEqualTo(4));
    expect(dorsuMainCampusBoundary.last, dorsuMainCampusBoundary.first);
  });

  test('the centre is inside the campus', () {
    expect(isInsideDorsuCampus(dorsuCampusCenter), isTrue);
  });

  test('the bounds hold every corner', () {
    for (final corner in dorsuMainCampusBoundary) {
      expect(dorsuCampusBounds.contains(corner), isTrue, reason: '$corner');
    }
  });

  test('campus buildings are inside, places off campus are not', () {
    // From OpenStreetMap: the Administration Building and the gymnasium.
    expect(isInsideDorsuCampus(const LatLng(6.93212, 126.25529)), isTrue);
    expect(isInsideDorsuCampus(const LatLng(6.93105, 126.25586)), isTrue);

    // Davao City, far away; Mati's city centre, a few kilometres off.
    expect(isInsideDorsuCampus(const LatLng(7.0731, 125.6128)), isFalse);
    expect(isInsideDorsuCampus(const LatLng(6.9551, 126.2166)), isFalse);
    // Just outside the bounding box, and inside the box but past the west
    // corner's diagonal edge.
    expect(isInsideDorsuCampus(const LatLng(6.9340, 126.2545)), isFalse);
    expect(isInsideDorsuCampus(const LatLng(6.9300, 126.2530)), isFalse);
  });
}
