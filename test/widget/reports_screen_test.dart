import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/constants/damage_categories.dart';
import 'package:gsuhub/core/enums/priority_level.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/features/damage_reports/data/models/damage_report.dart';
import 'package:gsuhub/features/damage_reports/presentation/reports_screen.dart';

import '../support/fake_admin_backend.dart';

/// Damage Reports table, filters and pagination (Objective 2.B).
void main() {
  DamageReport report({
    required String id,
    required String title,
    DamageCategory? category = DamageCategory.electrical,
    PriorityLevel requestorPriority = PriorityLevel.medium,
    PriorityLevel? officialPriority,
    ReportStatus status = ReportStatus.submitted,
    String reporter = 'Maria Santos',
    Duration filedAfter = Duration.zero,
  }) => DamageReport(
    id: id,
    reporterId: 'faculty-1',
    reporterName: reporter,
    title: title,
    description: 'Seeded for test.',
    category: category,
    facilityName: 'Engineering Building',
    requestorPriority: requestorPriority,
    officialPriority: officialPriority,
    status: status,
    submittedAt: DateTime.utc(2026, 9, 18).add(filedAfter),
    updatedAt: DateTime.utc(2026, 9, 18),
  );

  Future<void> pump(WidgetTester tester, List<DamageReport> reports) async {
    tester.view
      ..physicalSize = const Size(1600, 2400)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      fakeAdminScope(
        reports: Result.success(reports),
        child: const MaterialApp(home: Scaffold(body: ReportsScreen())),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Opens a filter dropdown and picks [option].
  Future<void> choose(
    WidgetTester tester,
    String dropdown,
    String option,
  ) async {
    await tester.tap(find.text(dropdown));
    await tester.pumpAndSettle();
    await tester.tap(find.text(option).last);
    await tester.pumpAndSettle();
  }

  group('duplicates (4.C)', () {
    testWidgets('marks the reports the duplicate rules flag', (tester) async {
      // Same facility, same type, filed together: flagged. The plumbing
      // report at the same facility, worded differently, is not.
      DamageReport atEngineering(DamageReport report, String description) =>
          report.copyWith(
            facilityId: 'fac-engineering',
            description: description,
          );
      await pump(tester, [
        atEngineering(
          report(id: 'rep-1', title: 'Lights flicker'),
          'All the lamps blink.',
        ),
        atEngineering(
          report(id: 'rep-2', title: 'Flickering lights'),
          'Since this morning.',
        ),
        atEngineering(
          report(
            id: 'rep-3',
            title: 'Clogged drain',
            category: DamageCategory.plumbing,
          ),
          'Water stands in the sink.',
        ),
      ]);

      expect(find.byTooltip('Possible duplicate of #REP-2'), findsOneWidget);
      expect(find.byTooltip('Possible duplicate of #REP-1'), findsOneWidget);
      expect(find.byIcon(Icons.content_copy_outlined), findsNWidgets(2));
    });
  });

  group('table', () {
    testWidgets('lists reports with their reporter and status', (tester) async {
      await pump(tester, [
        report(id: 'rep-1', title: 'Broken Ceiling Fan'),
        report(id: 'rep-2', title: 'Leaking Pipe', reporter: 'John Cruz'),
      ]);

      // The design's table carries no title column, so a row is
      // identified by its number, reporter, type and location.
      expect(find.text('#REP-1'), findsOneWidget);
      expect(find.text('Maria Santos'), findsOneWidget);
      expect(find.text('John Cruz'), findsOneWidget);
      expect(find.text('Electrical'), findsNWidgets(2));
      // The 2.A label for `submitted`, kept for 2.B.
      expect(find.text('PENDING'), findsWidgets);
    });

    testWidgets('an unclassified report says so rather than blank', (
      tester,
    ) async {
      await pump(tester, [
        report(id: 'rep-1', title: 'Ceiling stain', category: null),
      ]);

      expect(find.text('Unclassified'), findsOneWidget);
    });

    testWidgets('marks an unconfirmed priority apart from a confirmed one', (
      tester,
    ) async {
      await pump(tester, [
        report(
          id: 'rep-1',
          title: 'Unconfirmed',
          requestorPriority: PriorityLevel.high,
        ),
        report(
          id: 'rep-2',
          title: 'Confirmed',
          requestorPriority: PriorityLevel.low,
          officialPriority: PriorityLevel.high,
        ),
      ]);

      // The requestor's own priority is marked with an asterisk and a
      // tooltip; the administrator's confirmed one is not.
      expect(find.text('HIGH*'), findsOneWidget);
      expect(find.text('HIGH'), findsOneWidget);
    });

    testWidgets('shows an empty state on a database with no reports', (
      tester,
    ) async {
      await pump(tester, []);

      expect(
        find.text(
          'No damage reports have been submitted yet. They arrive here from the faculty and staff app.',
        ),
        findsOneWidget,
      );
    });
  });

  group('filters', () {
    testWidgets('damage type narrows the table', (tester) async {
      await pump(tester, [
        report(id: 'rep-1', title: 'Broken Ceiling Fan'),
        report(
          id: 'rep-2',
          title: 'Leaking Pipe',
          category: DamageCategory.plumbing,
        ),
      ]);

      await choose(tester, 'Damage Type', 'Plumbing');

      expect(find.text('#REP-2'), findsOneWidget);
      expect(find.text('#REP-1'), findsNothing);
    });

    testWidgets('status narrows the table', (tester) async {
      await pump(tester, [
        report(id: 'rep-1', title: 'Broken Ceiling Fan'),
        report(
          id: 'rep-2',
          title: 'Leaking Pipe',
          status: ReportStatus.approved,
        ),
      ]);

      await choose(tester, 'Status', 'APPROVED');

      expect(find.text('#REP-2'), findsOneWidget);
      expect(find.text('#REP-1'), findsNothing);
    });

    testWidgets('priority filters on the effective priority', (tester) async {
      // rep-2's official priority overrides the requestor's, so filtering
      // on CRITICAL must find it and not the one that merely asked for it.
      await pump(tester, [
        report(
          id: 'rep-1',
          title: 'Asked for critical',
          requestorPriority: PriorityLevel.critical,
          officialPriority: PriorityLevel.low,
        ),
        report(
          id: 'rep-2',
          title: 'Confirmed critical',
          requestorPriority: PriorityLevel.low,
          officialPriority: PriorityLevel.critical,
        ),
      ]);

      await choose(tester, 'Priority', 'CRITICAL');

      expect(find.text('#REP-2'), findsOneWidget);
      expect(find.text('#REP-1'), findsNothing);
    });

    testWidgets('a filter matching nothing says so, distinctly', (
      tester,
    ) async {
      await pump(tester, [report(id: 'rep-1', title: 'Broken Ceiling Fan')]);

      await choose(tester, 'Damage Type', 'Plumbing');

      // Different wording from "none have been submitted": the database is
      // not empty, the filter is just narrow.
      expect(
        find.text(
          'No reports match these filters. Clear a filter to see more.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('Clear all filters restores every row', (tester) async {
      await pump(tester, [
        report(id: 'rep-1', title: 'Broken Ceiling Fan'),
        report(
          id: 'rep-2',
          title: 'Leaking Pipe',
          category: DamageCategory.plumbing,
        ),
      ]);

      await choose(tester, 'Damage Type', 'Plumbing');
      expect(find.text('#REP-1'), findsNothing);

      await tester.tap(find.text('Clear all filters'));
      await tester.pumpAndSettle();

      expect(find.text('#REP-1'), findsOneWidget);
      expect(find.text('#REP-2'), findsOneWidget);
    });
  });

  group('pagination', () {
    // One priority, filed an hour apart: the list runs oldest first.
    List<DamageReport> many(int count) => [
      for (var i = 1; i <= count; i++)
        report(
          id: 'rep-$i',
          title: 'Report number $i',
          filedAfter: Duration(hours: i),
        ),
    ];

    testWidgets('splits the list into pages of ten', (tester) async {
      await pump(tester, many(12));

      expect(find.text('Showing 1 to 10 of 12 reports'), findsOneWidget);
      expect(find.text('#REP-1'), findsOneWidget);
      expect(find.text('#REP-11'), findsNothing);
    });

    testWidgets('the second page shows the remainder', (tester) async {
      await pump(tester, many(12));

      await tester.tap(find.text('2'));
      await tester.pumpAndSettle();

      expect(find.text('Showing 11 to 12 of 12 reports'), findsOneWidget);
      expect(find.text('#REP-11'), findsOneWidget);
      expect(find.text('#REP-1'), findsNothing);
    });

    testWidgets('filtering returns to the first page', (tester) async {
      // Otherwise a filter leaving three results while sitting on page two
      // shows an empty table that looks like a bug.
      await pump(tester, [
        ...many(12),
        report(
          id: 'rep-plumb',
          title: 'Leaking Pipe',
          category: DamageCategory.plumbing,
        ),
      ]);

      await tester.tap(find.text('2'));
      await tester.pumpAndSettle();
      expect(find.text('Showing 11 to 13 of 13 reports'), findsOneWidget);

      await choose(tester, 'Damage Type', 'Plumbing');

      expect(find.text('Showing 1 to 1 of 1 report'), findsOneWidget);
      expect(find.text('#REP-PLUMB'), findsOneWidget);
    });
  });

  // Since 2026-11-15 (§34): View, then one menu per row, in place of the
  // four icons, two of which were greyed out on every row; and no inert
  // emergency card under the table.
  group('row actions', () {
    Future<void> openMenu(WidgetTester tester, String id) async {
      await tester.tap(find.byTooltip('Actions for $id'));
      await tester.pumpAndSettle();
    }

    Future<void> closeMenu(WidgetTester tester) async {
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
    }

    bool enabled(WidgetTester tester, String label) => tester
        .widget<PopupMenuItem<Object?>>(
          find.ancestor(
            of: find.text(label),
            matching: find.byWidgetPredicate((w) => w is PopupMenuItem),
          ),
        )
        .enabled;

    testWidgets('every row has View and one menu; nothing sits greyed out', (
      tester,
    ) async {
      await pump(tester, [report(id: 'rep-1', title: 'Flickering Lights')]);

      expect(find.widgetWithText(OutlinedButton, 'View'), findsOneWidget);
      expect(find.byTooltip('Actions for #REP-1'), findsOneWidget);
      expect(find.byTooltip('Assign this report'), findsNothing);
      expect(
        find.byTooltip('Editing a submitted report is not an admin function.'),
        findsNothing,
      );
    });

    testWidgets('an approved report offers Open and Assign or schedule, not '
        'Archive', (tester) async {
      await pump(tester, [
        report(
          id: 'rep-1',
          title: 'Flickering Lights',
          status: ReportStatus.approved,
          officialPriority: PriorityLevel.high,
        ),
      ]);
      await openMenu(tester, '#REP-1');

      expect(enabled(tester, 'Open'), isTrue);
      expect(enabled(tester, 'Assign or schedule'), isTrue);
      expect(enabled(tester, 'Archive'), isFalse);
      expect(
        find.text('Only a closed, merged or rejected report can be archived.'),
        findsOneWidget,
      );
      // Rules of 2026-12-01: no Delete, no status shortcut.
      expect(find.textContaining('Delete'), findsNothing);
      expect(find.textContaining('status'), findsNothing);
    });

    testWidgets('Assign or schedule is offered whenever that step comes '
        'next; the report page says what it needs', (tester) async {
      await pump(tester, [
        report(
          id: 'rep-1',
          title: 'Flickering Lights',
          status: ReportStatus.approved,
        ),
      ]);
      await openMenu(tester, '#REP-1');

      expect(enabled(tester, 'Assign or schedule'), isTrue);
    });

    testWidgets('a submitted report has no Assign; a closed one archives', (
      tester,
    ) async {
      await pump(tester, [
        report(id: 'rep-1', title: 'Flickering Lights'),
        report(id: 'rep-2', title: 'Cracked Wall', status: ReportStatus.closed),
      ]);

      await openMenu(tester, '#REP-1');
      expect(find.text('Assign or schedule'), findsNothing);
      expect(enabled(tester, 'Archive'), isFalse);
      await closeMenu(tester);

      await openMenu(tester, '#REP-2');
      expect(enabled(tester, 'Archive'), isTrue);
    });

    testWidgets('the emergency card is gone; the campus map has the row', (
      tester,
    ) async {
      await pump(tester, [report(id: 'rep-1', title: 'Flickering Lights')]);

      expect(find.text('Need urgent assistance?'), findsNothing);
      expect(find.text('Dispatch Emergency Team'), findsNothing);
      expect(find.text('Campus map'), findsOneWidget);
    });
  });

  testWidgets('listed by priority, Critical first, the oldest first within '
      'each; a confirmed priority moves the report (2026-11-26)', (
    tester,
  ) async {
    await pump(tester, [
      report(id: 'low-old', title: 'Low', requestorPriority: PriorityLevel.low),
      report(
        id: 'high-new',
        title: 'High new',
        requestorPriority: PriorityLevel.high,
        filedAfter: const Duration(hours: 5),
      ),
      report(
        id: 'high-old',
        title: 'High old',
        requestorPriority: PriorityLevel.high,
        filedAfter: const Duration(hours: 1),
      ),
      report(
        id: 'r-crit',
        title: 'Critical',
        requestorPriority: PriorityLevel.low,
        officialPriority: PriorityLevel.critical,
        filedAfter: const Duration(hours: 9),
      ),
      report(id: 'r-medium', title: 'Medium'),
    ]);

    double rowOf(String id) =>
        tester.getTopLeft(find.text('#${id.toUpperCase()}')).dy;
    final order = ['r-crit', 'high-old', 'high-new', 'r-medium', 'low-old'];
    for (var i = 1; i < order.length; i++) {
      expect(
        rowOf(order[i - 1]),
        lessThan(rowOf(order[i])),
        reason: '${order[i - 1]} before ${order[i]}',
      );
    }
  });
}
