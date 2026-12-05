import 'dart:ui' show SemanticsAction, Tristate;

import 'package:flutter/rendering.dart' show SemanticsNode;
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/app.dart';
import 'package:gsuhub/core/constants/damage_categories.dart';
import 'package:gsuhub/core/enums/priority_level.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/core/enums/work_order_status.dart';
import 'package:gsuhub/core/services/storage/browser_storage.dart';
import 'package:gsuhub/core/theme/theme_choice.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/features/damage_reports/data/models/damage_report.dart';
import 'package:gsuhub/features/dashboard/presentation/dashboard_screen.dart';
import 'package:gsuhub/features/work_orders/data/models/work_order.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_admin_backend.dart';

/// The dashboard to a screen reader and to low vision (2026-12-04), in
/// light and in dark: every control named, text that can be read, the
/// parts announced as headings, the charts said in words.
void main() {
  final now = DateTime.now();
  var n = 0;
  DamageReport report(
    String title,
    ReportStatus status, {
    PriorityLevel requested = PriorityLevel.medium,
    PriorityLevel? official,
    int daysAgo = 0,
  }) {
    n++;
    return DamageReport(
      id: 'rep-$n',
      reporterId: 'faculty-1',
      reporterName: 'Maria Santos',
      title: title,
      description: 'Seeded.',
      category: DamageCategory.values[n % DamageCategory.values.length],
      facilityId: 'b-$n',
      facilityName: 'Building $n',
      requestorPriority: requested,
      officialPriority: official,
      status: status,
      submittedAt: now.subtract(Duration(days: daysAgo, hours: n)).toUtc(),
      updatedAt: now.subtract(Duration(days: daysAgo)).toUtc(),
    );
  }

  final reports = [
    report('Broken ceiling fan', ReportStatus.submitted),
    report(
      'Leaking pipe',
      ReportStatus.assigned,
      official: PriorityLevel.high,
      daysAgo: 1,
    ),
    report('Flickering lights', ReportStatus.inProgress, daysAgo: 2),
    report('Cracked wall', ReportStatus.completed, daysAgo: 3),
    report(
      'Aircon not cooling',
      ReportStatus.underReview,
      requested: PriorityLevel.critical,
      daysAgo: 4,
    ),
    report('Duplicate leak', ReportStatus.merged, daysAgo: 5),
  ];

  final late = WorkOrder(
    id: 'wo-1',
    reportIds: const ['rep-2'],
    title: 'Repair the pipe',
    description: 'Seeded.',
    category: DamageCategory.plumbing,
    priority: PriorityLevel.high,
    status: WorkOrderStatus.inProgress,
    assignedPersonnelIds: const ['p-1'],
    facilityName: 'Building 2',
    scheduledFor: now.subtract(const Duration(days: 3)).toUtc(),
    createdBy: 'admin-1',
    createdAt: now.subtract(const Duration(days: 10)).toUtc(),
    updatedAt: now.toUtc(),
  );

  Future<void> pump(WidgetTester tester, {required bool dark}) async {
    tester.view
      ..physicalSize = const Size(1600, 2400)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      fakeAdminScope(
        reports: Result.success(reports),
        workOrders: Result.success([late]),
        personnel: Result.success([
          fakePersonnel(id: 'p-1', fullName: 'Ana Busy'),
          fakePersonnel(id: 'p-2', fullName: 'Ben Free'),
        ]),
        extraOverrides: [
          browserStorageProvider.overrideWithValue(
            MemoryBrowserStorage({
              if (dark) ThemeChoiceController.storageKey: 'dark',
            }),
          ),
        ],
        child: const GsuhubApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';

    testWidgets('$mode: every control on the page is named', (tester) async {
      final semantics = tester.ensureSemantics();
      await pump(tester, dark: dark);
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

      // And what is said to be a button can be pressed: a label written
      // over a control must not take its action away (2026-12-04).
      // The page's own: the console's sidebar and bar are not this brief's.
      final page = tester.getSemantics(
        find
            .descendant(
              of: find.byType(DashboardScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      final mute = <String>[];
      var buttons = 0;
      void visit(SemanticsNode node) {
        if (_isButton(node)) {
          buttons++;
          if (!_canPress(node)) mute.add(node.label);
        }
        node.visitChildren((child) {
          visit(child);
          return true;
        });
      }

      visit(page);
      expect(buttons, greaterThan(20), reason: 'the page was walked');
      expect(mute, isEmpty, reason: 'buttons a screen reader cannot press');
      semantics.dispose();
    });

    testWidgets('$mode: its text can be read against what it sits on', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pump(tester, dark: dark);
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      for (final tab in ['priority', 'categories', 'buildings']) {
        await tester.tap(find.byKey(ValueKey('insights-tab-$tab')));
        await tester.pumpAndSettle();
        await expectLater(
          tester,
          meetsGuideline(textContrastGuideline),
          reason: tab,
        );
      }
      semantics.dispose();
    });
  }

  testWidgets('each part is a heading, and each chart is said in words', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, dark: false);

    for (final title in [
      'Dashboard',
      'Needs attention',
      'Team',
      'Recently filed',
      'Insights',
    ]) {
      expect(
        tester.getSemantics(find.text(title).last),
        matchesSemantics(label: title, isHeader: true),
        reason: title,
      );
    }
    // Status: the bar in one sentence; the merged report is not counted.
    expect(find.bySemanticsLabel(RegExp(r'^5 reports: ')), findsOneWidget);
    // Priority: a sentence a level.
    await tester.tap(find.byKey(const ValueKey('insights-tab-priority')));
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsLabel(RegExp(r'^Critical: 1 report, 1 open')),
      findsOneWidget,
    );
    // The tabs say which is chosen, and can be pressed.
    expect(
      tester.getSemantics(find.byKey(const ValueKey('insights-tab-priority'))),
      matchesSemantics(
        label: 'Priority',
        isButton: true,
        isSelected: true,
        isInMutuallyExclusiveGroup: true,
        hasSelectedState: true,
        hasTapAction: true,
      ),
    );
    // Category: the ring in one sentence.
    await tester.tap(find.byKey(const ValueKey('insights-tab-categories')));
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsLabel(RegExp(r'^Reports by category: ')),
      findsOneWidget,
    );
    semantics.dispose();
  });
}

bool _isButton(SemanticsNode node) =>
    node.getSemanticsData().flagsCollection.isButton;

/// Pressable, or a button switched off on purpose.
bool _canPress(SemanticsNode node) {
  final data = node.getSemanticsData();
  return data.hasAction(SemanticsAction.tap) ||
      data.flagsCollection.isEnabled == Tristate.isFalse;
}
