// Screenshots of representative screens, for the redesign (2026-12-05).
//
// Not part of `flutter test`: it lives outside test/ and writes PNGs rather
// than checking anything. Run from the repo root:
//
//   flutter test tool/screenshots/redesign_shots_test.dart --update-goldens \
//     --dart-define=SHOTS_DIR=docs/screenshots/redesign/after
//
// Each screen is drawn by Flutter itself, with the app's real fonts and
// icons, from the same sample data the widget tests use: the web build
// needs a signed-in account and a database, which a screenshot run should
// not touch. The console is drawn at a desktop width and a phone width;
// the phone apps at a phone width and a tablet width. Light and dark.

import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/app.dart';
import 'package:gsuhub/core/constants/app_colors.dart';
import 'package:gsuhub/core/constants/damage_categories.dart';
import 'package:gsuhub/core/enums/priority_level.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/core/enums/work_order_status.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/core/services/storage/browser_storage.dart';
import 'package:gsuhub/core/theme/theme_choice.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/features/damage_reports/data/models/damage_report.dart';
import 'package:gsuhub/features/work_orders/data/models/work_order.dart';

import '../../test/support/app_fonts.dart';
import '../../test/support/fake_admin_backend.dart';
import '../../test/support/fake_personnel_app.dart';
import '../../test/support/fake_requestor_app.dart';

const String _dir = String.fromEnvironment(
  'SHOTS_DIR',
  defaultValue: 'docs/screenshots/redesign/after',
);

Uri _file(String name) {
  // An absolute folder as given; a relative one from the repo root.
  final absolute = RegExp(r'^([A-Za-z]:|/)').hasMatch(_dir);
  return Uri.file(
    absolute ? '$_dir/$name.png' : '${Directory.current.path}/$_dir/$name.png',
  );
}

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

/// Every image in assets/images decoded, so photos and the logo are in
/// the picture: a widget test does not wait for images by itself.
Future<void> _images(WidgetTester tester) async {
  final context = tester.element(find.byType(MaterialApp));
  final files = Directory('assets/images')
      .listSync()
      .whereType<File>()
      .where((f) => RegExp(r'\.(png|jpe?g)$').hasMatch(f.path))
      .map((f) => 'assets/images/${f.uri.pathSegments.last}');
  await tester.runAsync(() async {
    for (final path in files) {
      await precacheImage(AssetImage(path), context);
    }
  });
}

Future<void> _shoot(WidgetTester tester, String name) async {
  // Real shadows: a widget test draws elevation as a solid black outline
  // unless told otherwise. Put back before the test ends, as the test
  // framework checks.
  debugDisableShadows = false;
  try {
    await _draw(tester, name);
  } finally {
    debugDisableShadows = true;
  }
}

Future<void> _draw(WidgetTester tester, String name) async {
  // Everything laid out again, so elevation is painted with its shadow.
  for (final element in find.byType(Material).evaluate()) {
    element.markNeedsBuild();
  }
  await tester.pumpAndSettle();
  await _images(tester);
  // Rebuilt, so the decoded images are drawn.
  for (final element in find.byType(Image).evaluate()) {
    element.markNeedsBuild();
  }
  await tester.pumpAndSettle();
  await expectLater(find.byType(MaterialApp), matchesGoldenFile(_file(name)));
}

void _size(WidgetTester tester, Size size) {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

void main() {
  setUpAll(() async {
    await loadAppFonts();
    await _icons();
  });
  tearDown(() => AppColors.brightness = Brightness.light);

  // ------------------------------------------------------------ sign-in

  // The console's sign-in page: always light. The desktop page is long, so
  // it is drawn at the top and twice more, scrolled down to the overview.
  for (final (label, size, offsets) in [
    ('desktop', const Size(1440, 900), const [0.0, 900.0, 1800.0]),
    ('phone', const Size(390, 844), const [0.0]),
  ]) {
    final name = 'admin_login_$label';
    testWidgets(name, (tester) async {
      _size(tester, size);
      await tester.pumpWidget(
        fakeAdminScope(user: null, child: const GsuhubApp()),
      );
      for (final (i, offset) in offsets.indexed) {
        if (offset > 0) {
          tester
              .state<ScrollableState>(find.byType(Scrollable).first)
              .position
              .jumpTo(offset);
        }
        await _shoot(tester, i == 0 ? name : '${name}_${i + 1}');
      }
    });
  }

  // ------------------------------------------------------------ admin

  DamageReport report(
    String id,
    ReportStatus status,
    DamageCategory category,
    String building, {
    PriorityLevel priority = PriorityLevel.high,
    int daysAgo = 1,
  }) => DamageReport(
    id: id,
    reporterId: 'faculty-1',
    reporterName: 'Maria Santos',
    title: 'Report $id',
    description: 'Seeded for the screenshots.',
    category: category,
    facilityId: building.toLowerCase(),
    facilityName: building,
    requestorPriority: priority,
    status: status,
    submittedAt: clock.now().subtract(Duration(days: daysAgo)).toUtc(),
    updatedAt: clock.now().subtract(Duration(days: daysAgo)).toUtc(),
  );

  List<DamageReport> adminReports() => [
    report(
      'rpt-0101',
      ReportStatus.submitted,
      DamageCategory.electrical,
      'Engineering Building',
      priority: PriorityLevel.critical,
    ),
    report(
      'rpt-0102',
      ReportStatus.underReview,
      DamageCategory.plumbing,
      'Science Building',
      daysAgo: 2,
    ),
    report(
      'rpt-0103',
      ReportStatus.approved,
      DamageCategory.airConditioning,
      'Main Library',
    ),
    report(
      'rpt-0104',
      ReportStatus.assigned,
      DamageCategory.structural,
      'Engineering Building',
      priority: PriorityLevel.medium,
      daysAgo: 4,
    ),
    report(
      'rpt-0105',
      ReportStatus.inProgress,
      DamageCategory.carpentry,
      'Gymnasium',
      daysAgo: 6,
    ),
    report(
      'rpt-0106',
      ReportStatus.forReview,
      DamageCategory.electrical,
      'Science Building',
      priority: PriorityLevel.low,
    ),
    report(
      'rpt-0107',
      ReportStatus.completed,
      DamageCategory.cleaningAndSanitation,
      'Admin Building',
      daysAgo: 9,
    ),
    report(
      'rpt-0108',
      ReportStatus.closed,
      DamageCategory.plumbing,
      'Main Library',
      priority: PriorityLevel.medium,
      daysAgo: 12,
    ),
    report(
      'rpt-0109',
      ReportStatus.submitted,
      DamageCategory.generalMaintenance,
      'Engineering Building',
      daysAgo: 3,
    ),
    report(
      'rpt-0110',
      ReportStatus.rejected,
      DamageCategory.electrical,
      'Gymnasium',
      priority: PriorityLevel.low,
      daysAgo: 7,
    ),
  ];

  for (final dark in [false, true]) {
    for (final (label, size) in [
      ('desktop', const Size(1440, 1000)),
      ('phone', const Size(390, 844)),
    ]) {
      final name = 'admin_dashboard_${label}_${dark ? 'dark' : 'light'}';
      testWidgets(name, (tester) async {
        _size(tester, size);
        await tester.pumpWidget(
          fakeAdminScope(
            reports: Result.success(adminReports()),
            workOrders: Result.success([
              WorkOrder(
                id: 'wo-0201',
                reportIds: const ['rpt-0105'],
                title: 'Loose bleacher boards',
                description: 'x',
                category: DamageCategory.carpentry,
                priority: PriorityLevel.high,
                status: WorkOrderStatus.inProgress,
                assignedPersonnelIds: const ['p-1'],
                scheduledFor: clock.now().subtract(const Duration(days: 2)),
                createdBy: 'admin-1',
                createdAt: clock.now().subtract(const Duration(days: 5)),
                updatedAt: clock.now(),
              ),
            ]),
            personnel: Result.success([
              fakePersonnel(id: 'p-1', fullName: 'Ana Reyes'),
              fakePersonnel(id: 'p-2', fullName: 'Ben Cruz'),
            ]),
            extraOverrides: [
              browserStorageProvider.overrideWithValue(
                MemoryBrowserStorage({
                  ThemeChoiceController.storageKey: dark ? 'dark' : 'light',
                }),
              ),
            ],
            child: const GsuhubApp(),
          ),
        );
        await _shoot(tester, name);
      });
    }
  }

  // ------------------------------------------------------------ faculty

  for (final dark in [false, true]) {
    for (final (label, size) in [
      ('phone', const Size(390, 844)),
      ('tablet', const Size(1024, 768)),
    ]) {
      final name = 'faculty_home_${label}_${dark ? 'dark' : 'light'}';
      testWidgets(name, (tester) async {
        if (dark) {
          tester.platformDispatcher.platformBrightnessTestValue =
              Brightness.dark;
          addTearDown(
            tester.platformDispatcher.clearPlatformBrightnessTestValue,
          );
        }
        final harness = RequestorHarness(
          reports: [
            fakeMyReport(
              'rpt-0301',
              status: ReportStatus.inProgress,
              workOrderId: 'wo-1',
            ),
            fakeMyReport(
              'rpt-0302',
              title: 'Leaking faucet',
              status: ReportStatus.underReview,
              location: 'Admin Building, Restroom 2',
            ),
            fakeMyReport(
              'rpt-0303',
              title: 'Broken window latch',
              status: ReportStatus.completed,
              location: 'Main Library, Reading Area',
            ),
            fakeMyReport(
              'rpt-0304',
              title: 'Flickering lights',
              location: 'Engineering Building, Room 101',
            ),
          ],
        );
        await harness.pump(tester);
        _size(tester, size);
        await _shoot(tester, name);
      });
    }
  }

  // ------------------------------------------------------------ utility

  // Home: the header's bell and the My Work Orders cards (2026-12-08).
  for (final dark in [false, true]) {
    final name = 'utility_home_phone_${dark ? 'dark' : 'light'}';
    testWidgets(name, (tester) async {
      if (dark) {
        tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      }
      final harness = PersonnelHarness();
      await tester.runAsync(
        () => harness.seedJob(status: WorkOrderStatus.inProgress),
      );
      // Home at a phone size: the harness's defaults.
      await harness.pump(tester);
      await _shoot(tester, name);
    });
  }

  for (final dark in [false, true]) {
    for (final (label, size) in [
      ('phone', const Size(390, 844)),
      ('tablet', const Size(1024, 768)),
    ]) {
      final name = 'utility_work_order_${label}_${dark ? 'dark' : 'light'}';
      testWidgets(name, (tester) async {
        if (dark) {
          tester.platformDispatcher.platformBrightnessTestValue =
              Brightness.dark;
          addTearDown(
            tester.platformDispatcher.clearPlatformBrightnessTestValue,
          );
        }
        final harness = PersonnelHarness();
        await tester.runAsync(
          () => harness.seedJob(status: WorkOrderStatus.inProgress),
        );
        await harness.pump(
          tester,
          start: RoutePaths.personnelWorkOrderFor('wo-1'),
          size: size,
        );
        await _shoot(tester, name);
      });
    }
  }
}
