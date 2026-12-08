import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/geo/dorsu_campus.dart';
import 'package:gsuhub/core/services/location_service.dart';
import 'package:gsuhub/features/map_view/presentation/widgets/campus_boundary_layer.dart';
import 'package:gsuhub/features/map_view/presentation/widgets/geo_tag_map.dart';
import 'package:latlong2/latlong.dart';

/// The faculty app's pin picker and geo-tag preview with the DOrSU campus
/// outline (2026-12-08). No tiles are fetched.
void main() {
  const onCampus = GeoCoordinates(latitude: 6.93212, longitude: 126.25529);
  const offCampus = GeoCoordinates(latitude: 7.0731, longitude: 125.6128);

  /// What "Use this location" sent back, once it has been pressed.
  GeoCoordinates? picked;
  setUp(() => picked = null);

  /// Opens the picker on [start] on a 360×800 phone.
  Future<void> pickFrom(WidgetTester tester, GeoCoordinates? start) async {
    tester.view
      ..physicalSize = const Size(360, 800)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          mapTileLayerProvider.overrideWithValue(const SizedBox.shrink()),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => picked = await Navigator.of(context)
                  .push<GeoCoordinates>(
                    MaterialPageRoute(
                      builder: (_) => MapPinPickerScreen(start: start),
                    ),
                  ),
              child: const Text('Pick'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Pick'));
    await tester.pumpAndSettle();
  }

  MapOptions optionsOf(WidgetTester tester) =>
      tester.widget<FlutterMap>(find.byType(FlutterMap)).options;

  testWidgets('draws the campus outline and keeps the map on the campus', (
    tester,
  ) async {
    await pickFrom(tester, onCampus);

    expect(find.byType(CampusBoundaryLayer), findsOneWidget);
    final polygon = tester
        .widget<PolygonLayer>(find.byType(PolygonLayer))
        .polygons
        .single;
    expect(polygon.points, dorsuMainCampusBoundary);

    final options = optionsOf(tester);
    expect(options.cameraConstraint, same(campusCameraConstraint));
    expect(options.minZoom, campusMinZoom);
    // A point on the campus: the map opens on it, as before.
    expect(options.initialCameraFit, isNull);
    expect(options.initialCenter, const LatLng(6.93212, 126.25529));
  });

  testWidgets('with no point yet, it opens on the whole campus', (
    tester,
  ) async {
    await pickFrom(tester, null);

    expect(optionsOf(tester).initialCameraFit, isA<FitBounds>());
    expect(
      find.text('Move the map until the pin sits on the damage.'),
      findsOneWidget,
    );
  });

  testWidgets('a point off the campus opens on the campus and says why, and '
      'the pin sends back where it sits', (tester) async {
    await pickFrom(tester, offCampus);

    expect(optionsOf(tester).initialCameraFit, isA<FitBounds>());
    expect(
      find.textContaining('Your phone placed you outside the campus.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Use this location'));
    await tester.pumpAndSettle();
    expect(picked, isNotNull);
    expect(
      isInsideDorsuCampus(LatLng(picked!.latitude, picked!.longitude)),
      isTrue,
      reason: 'what the pin showed: the campus, not the far-off fix',
    );
  });

  testWidgets('the preview draws the campus outline around the geo-tag', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          mapTileLayerProvider.overrideWithValue(const SizedBox.shrink()),
        ],
        child: const MaterialApp(
          home: Scaffold(body: GeoTagMapPreview(point: onCampus)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(CampusBoundaryLayer), findsOneWidget);
    // Not interactive, and not held to the campus: a geo-tag from off the
    // campus is still shown where it is.
    expect(optionsOf(tester).cameraConstraint, isNot(campusCameraConstraint));
  });
}
