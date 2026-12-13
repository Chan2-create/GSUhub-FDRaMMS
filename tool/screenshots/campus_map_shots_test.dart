// Screenshots of the campus maps with the DOrSU outline (2026-12-08): the
// faculty app's pin picker on a 360×800 phone, and the console's campus map
// at 1440×900 with its key and a pin's popup open.
//
// Not part of `flutter test`: it lives outside test/ and writes PNGs. The
// map tiles come from a folder of OpenStreetMap tiles on disk
// ({z}/{x}/{y}.png), so the run fetches nothing:
//
//   flutter test tool/screenshots/campus_map_shots_test.dart --update-goldens \
//     --dart-define=SHOTS_DIR=<folder for the PNGs> \
//     --dart-define=TILES_DIR=<folder of tiles>
//
// Without TILES_DIR the maps are drawn with no tiles: the outline, pins,
// key and popup still show.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/constants/app_colors.dart';
import 'package:gsuhub/core/data/geo_coordinates.dart';
import 'package:gsuhub/core/enums/priority_level.dart';
import 'package:gsuhub/core/enums/user_role.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/core/theme/app_theme.dart';
import 'package:gsuhub/features/facilities/data/models/building.dart';
import 'package:gsuhub/features/map_view/presentation/widgets/geo_tag_map.dart';

import '../../test/support/app_fonts.dart';
import '../../test/support/fake_firestore_repositories.dart';
import '../../test/support/fake_personnel_app.dart';

const String _dir = String.fromEnvironment(
  'SHOTS_DIR',
  defaultValue: 'docs/screenshots/campus_map',
);
const String _tiles = String.fromEnvironment('TILES_DIR');

Uri _file(String name) {
  final absolute = RegExp(r'^([A-Za-z]:|/)').hasMatch(_dir);
  return Uri.file(
    absolute ? '$_dir/$name.png' : '${Directory.current.path}/$_dir/$name.png',
  );
}

/// A 1×1 transparent PNG, for a tile the folder does not have.
final Uint8List _blank = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, //
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0B, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x60, 0x00, 0x02, 0x00,
  0x00, 0x05, 0x00, 0x01, 0x7A, 0x5E, 0xAB, 0x3F, 0x00, 0x00, 0x00, 0x00,
  0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

/// OpenStreetMap tiles read from [_tiles] instead of the network. One
/// image per tile, kept, so [_decodeTiles] can decode them in real time —
/// a widget test's clock never lets an image finish by itself.
class _DiskTiles extends TileProvider {
  static final Map<String, MemoryImage> requested = {};

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    final path =
        '$_tiles/${coordinates.z}/${coordinates.x}/${coordinates.y}.png';
    return requested.putIfAbsent(path, () {
      final file = File(path);
      return MemoryImage(
        _tiles.isNotEmpty && file.existsSync()
            ? file.readAsBytesSync()
            : _blank,
      );
    });
  }
}

Future<void> _decodeTiles(WidgetTester tester) async {
  final context = tester.element(find.byType(MaterialApp));
  await tester.runAsync(() async {
    for (final image in _DiskTiles.requested.values.toList()) {
      await precacheImage(image, context);
    }
  });
}

final Widget _tileLayer = TileLayer(
  urlTemplate: 'disk://{z}/{x}/{y}.png',
  userAgentPackageName: 'com.dorsu.gsuhub',
  tileProvider: _DiskTiles(),
  // No fade-in: the picture is taken once the tiles are in.
  tileDisplay: const TileDisplay.instantaneous(),
);

Future<void> _icons() async {
  final flutter = Platform.environment['FLUTTER_ROOT'] ?? 'C:/flutter';
  final font = File(
    '$flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf',
  );
  if (!font.existsSync()) return;
  final loader = FontLoader('MaterialIcons')
    ..addFont(Future.value(ByteData.sublistView(font.readAsBytesSync())));
  await loader.load();
}

/// Lets the tiles decode (real time, outside the fake clock), then draws.
Future<void> _shoot(WidgetTester tester, String name) async {
  debugDisableShadows = false;
  try {
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      await _decodeTiles(tester);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
    }
    await tester.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile(_file(name)));
  } finally {
    debugDisableShadows = true;
  }
}

void main() {
  setUpAll(() async {
    await loadAppFonts();
    await _icons();
  });

  testWidgets('faculty_pin_picker_phone', (tester) async {
    tester.view
      ..physicalSize = const Size(360, 800)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    AppColors.brightness = Brightness.light;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [mapTileLayerProvider.overrideWithValue(_tileLayer)],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(Brightness.light),
          // No point yet: the picker opens on the whole campus.
          home: const MapPinPickerScreen(start: null),
        ),
      ),
    );
    await _shoot(tester, 'faculty_pin_picker_phone');
  });

  testWidgets('admin_campus_map_desktop', (tester) async {
    final app = PersonnelHarness(signedIn: fakeAdministrator);
    await tester.runAsync(() async {
      await app.data.addPersonnel(
        fakeAdministrator.uid,
        role: UserRole.admin,
        fullName: 'Ramon Dela Cruz',
      );
      // Spots from OpenStreetMap's campus buildings.
      for (final (id, title, priority, lat, lng) in [
        ('rep-1', 'Exposed wiring', PriorityLevel.critical, 6.93212, 126.25529),
        ('rep-2', 'Leaking pipe', null, 6.93238, 126.25477),
        ('rep-3', 'Broken window', PriorityLevel.medium, 6.93105, 126.25586),
        ('rep-4', 'Loose handrail', PriorityLevel.low, 6.93106, 126.25377),
        ('rep-5', 'Cracked wall', PriorityLevel.high, 6.93269, 126.25350),
        ('rep-6', 'Fallen signboard', PriorityLevel.low, 6.9551, 126.2166),
      ]) {
        await app.data.addReport(
          id,
          title: title,
          officialPriority: priority,
          coordinates: GeoCoordinates(latitude: lat, longitude: lng),
          submittedAt: DateTime.utc(2026, 12, int.parse(id.substring(4))),
        );
      }
      await app.data.facilities.createBuilding(
        draft: const BuildingDraft(
          name: 'Administration Building',
          code: 'A',
          latitude: 6.93190,
          longitude: 126.25540,
        ),
        actor: FirestoreHarness.admin,
      );
    });
    await app.pump(
      tester,
      start: RoutePaths.adminReports,
      size: const Size(1440, 900),
      mapTiles: _tileLayer,
    );
    // The map in the middle of the window.
    await tester.ensureVisible(find.byKey(const ValueKey('map-key')));
    await tester.pumpAndSettle();
    await Scrollable.ensureVisible(
      tester.element(find.byKey(const ValueKey('report-map-panel'))),
      alignment: 0.6,
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byTooltip('Leaking pipe, Engineering Building', skipOffstage: false),
    );
    await tester.pumpAndSettle();
    await _shoot(tester, 'admin_campus_map_desktop');
  });
}
