import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/core/enums/user_role.dart';
import 'package:gsuhub/core/enums/work_order_status.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/core/utils/display_id.dart';

import '../support/fake_personnel_app.dart';

/// Export work order (2026-12-09): a report on GSU's paper Work Order Form,
/// FM-DOrSU-GENSRVC-04, from its row on Damage Reports or its own page. On
/// every status; one not completed or closed asks first.
void main() {
  final id = DisplayId.report('rep-1');
  final fileName = 'work-order-form-$id.pdf';

  /// Lets a dialog or a snack bar come in. Not pumpAndSettle: a report's
  /// page under way has a looping animation.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<PersonnelHarness> console(
    WidgetTester tester, {
    required ReportStatus status,
    WorkOrderStatus? workOrder,
    String start = '',
  }) async {
    final app = PersonnelHarness(signedIn: fakeAdministrator);
    await app.data.addPersonnel(fakeAdministrator.uid, role: UserRole.admin);
    await app.data.addPersonnel('personnel-1');
    await app.data.addReport(
      'rep-1',
      status: status,
      workOrderId: workOrder == null ? null : 'wo-1',
    );
    if (workOrder != null) {
      await app.data.addWorkOrder(
        'wo-1',
        reportIds: ['rep-1'],
        status: workOrder,
      );
    }
    await app.pump(
      tester,
      start: start.isEmpty ? RoutePaths.adminReportDetailFor('rep-1') : start,
      size: const Size(1440, 1400),
    );
    return app;
  }

  /// Presses [finder] and waits, in real time, for the PDF to be saved.
  Future<void> exportBy(
    WidgetTester tester,
    PersonnelHarness app,
    Finder finder,
  ) async {
    await tester.runAsync(() async {
      await tester.tap(finder);
      for (var i = 0; i < 50 && app.downloads.savedBytes.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await tester.pump();
      }
    });
    await settle(tester);
  }

  final button = find.byKey(const ValueKey('export-work-order'));

  testWidgets('a report not yet completed asks first; Cancel saves nothing', (
    tester,
  ) async {
    final app = await console(
      tester,
      status: ReportStatus.inProgress,
      workOrder: WorkOrderStatus.inProgress,
    );

    await tester.tap(button);
    await settle(tester);
    expect(find.text('This report is not completed yet'), findsOneWidget);
    expect(find.textContaining('only have what has been done'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await settle(tester);
    expect(app.downloads.savedBytes, isEmpty);

    await tester.tap(button);
    await settle(tester);
    await exportBy(
      tester,
      app,
      find.byKey(const ValueKey('export-work-order-anyway')),
    );

    final saved = app.downloads.savedBytes.single;
    expect(saved.fileName, fileName);
    expect(String.fromCharCodes(saved.bytes.take(5)), '%PDF-');
    expect(find.textContaining('Saved the Work Order Form'), findsOneWidget);
  });

  testWidgets('a completed report is saved without asking', (tester) async {
    final app = await console(
      tester,
      status: ReportStatus.completed,
      workOrder: WorkOrderStatus.completed,
    );

    await exportBy(tester, app, button);

    expect(find.text('This report is not completed yet'), findsNothing);
    expect(app.downloads.savedBytes.single.fileName, fileName);
  });

  testWidgets('a report just filed, with no work order, exports too', (
    tester,
  ) async {
    final app = await console(tester, status: ReportStatus.submitted);

    await tester.tap(button);
    await settle(tester);
    await exportBy(
      tester,
      app,
      find.byKey(const ValueKey('export-work-order-anyway')),
    );

    expect(app.downloads.savedBytes.single.fileName, fileName);
  });

  testWidgets("from the report's row menu on Work Order Reports", (
    tester,
  ) async {
    final app = await console(
      tester,
      status: ReportStatus.closed,
      workOrder: WorkOrderStatus.completed,
      start: RoutePaths.adminReports,
    );

    // The menu button shows on the row a mouse is over.
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    final row = tester.getCenter(find.text(id));
    await mouse.addPointer(location: row);
    await mouse.moveTo(row);
    await settle(tester);
    final menu = find.byTooltip('Actions for $id');
    await tester.ensureVisible(menu);
    await settle(tester);
    await tester.tap(menu);
    await settle(tester);
    await mouse.removePointer();

    await exportBy(tester, app, find.text('Export work order'));

    expect(app.downloads.savedBytes.single.fileName, fileName);
  });
}
