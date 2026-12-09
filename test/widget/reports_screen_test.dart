import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/constants/damage_categories.dart';
import 'package:gsuhub/core/enums/priority_level.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/features/audit/data/models/audit_actor.dart';
import 'package:gsuhub/features/damage_reports/data/models/damage_report.dart';
import 'package:gsuhub/features/damage_reports/presentation/reports_screen.dart';
import 'package:gsuhub/features/damage_reports/presentation/widgets/report_filter_bar.dart';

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

  /// Opens the desktop filter popover and picks [option].
  Future<void> choose(
    WidgetTester tester,
    String dropdown,
    String option,
  ) async {
    await tester.tap(find.text('Filters'));
    await tester.pumpAndSettle();
    final filterName = dropdown == 'Damage Type' ? 'Damage type' : dropdown;
    await tester.tap(find.text(filterName).first);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    await tester.tap(find.text(option).first);
    await tester.pumpAndSettle();
  }

  Future<TestGesture> hover(WidgetTester tester, Finder finder) async {
    final position = tester.getCenter(finder);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: position);
    await mouse.moveTo(position);
    await tester.pumpAndSettle();
    return mouse;
  }

  testWidgets('filter toolbar wraps cleanly at phone width', (tester) async {
    tester.view
      ..physicalSize = const Size(360, 900)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      fakeAdminScope(
        child: const MaterialApp(
          home: Scaffold(body: SingleChildScrollView(child: ReportFilterBar())),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Damage Type'), findsOneWidget);
    final filterLabel = tester.widget<Text>(find.text('Damage Type')).style!;
    expect(filterLabel.fontSize, 14);
    expect(filterLabel.fontWeight, FontWeight.w600);
    expect(find.text('Archived'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('screen fits desktop widths and keeps the compact phone UI', (
    tester,
  ) async {
    for (final width in [1024.0, 1280.0, 1920.0, 390.0]) {
      tester.view
        ..physicalSize = Size(width, 1100)
        ..devicePixelRatio = 1.0;

      await tester.pumpWidget(
        fakeAdminScope(
          child: const MaterialApp(home: Scaffold(body: ReportsScreen())),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull, reason: 'width $width');
      if (width < 720) {
        expect(find.byType(ReportFilterBar), findsOneWidget);
      } else {
        expect(find.text('Filters'), findsOneWidget);
      }
    }
    addTearDown(tester.view.reset);
  });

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
      expect(
        tester.widget<Text>(find.text('Broken Ceiling Fan')).style?.fontWeight,
        FontWeight.w600,
      );
      expect(find.text('Pending'), findsWidgets);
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

      // The dashboard indicator labels the requestor's priority as
      // unconfirmed and explains it in its tooltip.
      expect(find.text('High'), findsNWidgets(2));
      expect(
        find.byTooltip(
          'High priority, as the reporter asked; not yet confirmed by an administrator',
        ),
        findsOneWidget,
      );
    });

    testWidgets('shows an empty state on a database with no reports', (
      tester,
    ) async {
      await pump(tester, []);

      expect(find.text('No damage reports yet'), findsOneWidget);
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

      await choose(tester, 'Status', 'Approved');

      expect(find.text('#REP-2'), findsOneWidget);
      expect(find.text('#REP-1'), findsNothing);
    });

    testWidgets('status options scroll inside a bounded menu', (tester) async {
      await pump(tester, [report(id: 'rep-1', title: 'Broken Ceiling Fan')]);

      await tester.tap(find.text('Filters'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Status').first);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      final archived = find.text('Archived').first;
      await tester.ensureVisible(archived);
      await tester.pumpAndSettle();
      await tester.tap(archived);
      await tester.pumpAndSettle();

      expect(find.text('Status: Archived'), findsOneWidget);
      expect(find.text('Status'), findsOneWidget);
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

      await choose(tester, 'Priority', 'Critical');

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
      expect(find.text('No reports match these filters'), findsOneWidget);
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
    // One priority, filed an hour apart, all under review: the list runs
    // oldest first.
    List<DamageReport> many(int count) => [
      for (var i = 1; i <= count; i++)
        report(
          id: 'rep-$i',
          title: 'Report number $i',
          status: ReportStatus.underReview,
          filedAfter: Duration(hours: i),
        ),
    ];

    testWidgets('splits the list into pages of ten', (tester) async {
      await pump(tester, many(12));

      expect(find.text('1-10 of 12'), findsOneWidget);
      expect(find.text('#REP-1'), findsOneWidget);
      expect(find.text('#REP-11'), findsNothing);
    });

    testWidgets('the second page shows the remainder', (tester) async {
      await pump(tester, many(12));

      await tester.tap(find.byTooltip('Next page'));
      await tester.pumpAndSettle();

      expect(find.text('11-12 of 12'), findsOneWidget);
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

      await tester.tap(find.byTooltip('Next page'));
      await tester.pumpAndSettle();
      expect(find.text('11-13 of 13'), findsOneWidget);

      await choose(tester, 'Damage Type', 'Plumbing');

      expect(find.text('1-1 of 1'), findsOneWidget);
      expect(find.text('#REP-PLUMB'), findsOneWidget);
    });
  });

  // Since 2026-11-15 (§34): the row opens on tap, with one menu for
  // secondary actions; and no inert emergency card under the table.
  group('row actions', () {
    Future<void> openMenu(WidgetTester tester, String id) async {
      final mouse = await hover(tester, find.text(id));
      final menu = find.byTooltip('Actions for $id');
      await tester.ensureVisible(menu);
      await tester.tap(find.byTooltip('Actions for $id'));
      await tester.pumpAndSettle();
      await mouse.removePointer();
    }

    bool enabled(WidgetTester tester, String label) =>
        tester
            .widget<MenuItemButton>(
              find.ancestor(
                of: find.text(label),
                matching: find.byType(MenuItemButton),
              ),
            )
            .onPressed !=
        null;

    testWidgets('rows open directly and keep one menu for secondary actions', (
      tester,
    ) async {
      await pump(tester, [report(id: 'rep-1', title: 'Flickering Lights')]);

      expect(find.widgetWithText(OutlinedButton, 'View'), findsNothing);
      expect(find.byTooltip('Actions for #REP-1'), findsOneWidget);
      expect(find.byTooltip('Assign this report'), findsNothing);
      expect(
        find.byTooltip('Editing a submitted report is not an admin function.'),
        findsNothing,
      );
    });

    testWidgets('an approved report offers Assign or schedule; Archive says '
        'why it must wait', (tester) async {
      await pump(tester, [
        report(
          id: 'rep-1',
          title: 'Flickering Lights',
          status: ReportStatus.approved,
          officialPriority: PriorityLevel.high,
        ),
      ]);
      await openMenu(tester, '#REP-1');

      expect(find.text('Open'), findsNothing);
      expect(enabled(tester, 'Assign or schedule'), isTrue);
      expect(
        find.text('Only a closed, merged or rejected report can be archived.'),
        findsOneWidget,
      );
      // Rules of 2026-12-01: no Delete, no status shortcut.
      expect(find.textContaining('Delete'), findsNothing);
      expect(find.textContaining('status'), findsNothing);

      // Pressable since 2026-12-09 (greyed out, it looked broken): it
      // says why, and archives nothing.
      expect(enabled(tester, 'Archive'), isTrue);
      await tester.tap(find.text('Archive'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('report-not-archivable')),
        findsOneWidget,
      );
      expect(find.textContaining('Its work is still open.'), findsOneWidget);
      expect(find.text('Open report'), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('report-not-archivable')), findsNothing);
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

    testWidgets('a submitted report has no Assign, and Archive says to '
        'review it first', (tester) async {
      await pump(tester, [report(id: 'rep-1', title: 'Flickering Lights')]);

      await openMenu(tester, '#REP-1');
      expect(find.text('Assign or schedule'), findsNothing);
      await tester.tap(find.text('Archive'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Start its review'), findsOneWidget);
    });

    testWidgets('a closed report can be archived', (tester) async {
      await pump(tester, [
        report(id: 'rep-2', title: 'Cracked Wall', status: ReportStatus.closed),
      ]);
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
      'each once reviewed; a confirmed priority moves the report '
      '(2026-11-26)', (tester) async {
    await pump(tester, [
      report(
        id: 'low-old',
        title: 'Low',
        requestorPriority: PriorityLevel.low,
        status: ReportStatus.underReview,
      ),
      report(
        id: 'high-new',
        title: 'High new',
        requestorPriority: PriorityLevel.high,
        status: ReportStatus.underReview,
        filedAfter: const Duration(hours: 5),
      ),
      report(
        id: 'high-old',
        title: 'High old',
        requestorPriority: PriorityLevel.high,
        status: ReportStatus.underReview,
        filedAfter: const Duration(hours: 1),
      ),
      report(
        id: 'r-crit',
        title: 'Critical',
        requestorPriority: PriorityLevel.low,
        officialPriority: PriorityLevel.critical,
        status: ReportStatus.approved,
        filedAfter: const Duration(hours: 9),
      ),
      report(id: 'r-medium', title: 'Medium', status: ReportStatus.underReview),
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

  testWidgets('a new report comes first, above older Critical ones, the '
      'newest on top; once its review starts it moves to its priority '
      '(2026-12-10)', (tester) async {
    final reviewed = [
      report(
        id: 'crit-a',
        title: 'Critical A',
        officialPriority: PriorityLevel.critical,
        status: ReportStatus.approved,
      ),
      report(
        id: 'crit-b',
        title: 'Critical B',
        officialPriority: PriorityLevel.critical,
        status: ReportStatus.inProgress,
        filedAfter: const Duration(hours: 1),
      ),
      report(
        id: 'high-a',
        title: 'High A',
        requestorPriority: PriorityLevel.high,
        status: ReportStatus.underReview,
      ),
      report(
        id: 'med-old',
        title: 'Medium old',
        status: ReportStatus.underReview,
        filedAfter: const Duration(hours: 2),
      ),
      report(
        id: 'low-a',
        title: 'Low A',
        requestorPriority: PriorityLevel.low,
        status: ReportStatus.assigned,
      ),
    ];
    final newMedium = report(
      id: 'new-med',
      title: 'New medium',
      filedAfter: const Duration(hours: 10),
    );
    final newerLow = report(
      id: 'new-low',
      title: 'Newer low',
      requestorPriority: PriorityLevel.low,
      filedAfter: const Duration(hours: 11),
    );
    final reports = FakeDamageReportRepository(
      Result.success([...reviewed, newMedium, newerLow]),
    );
    tester.view
      ..physicalSize = const Size(1600, 2400)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      fakeAdminScope(
        reportRepository: reports,
        child: const MaterialApp(home: Scaffold(body: ReportsScreen())),
      ),
    );
    await tester.pumpAndSettle();

    double rowOf(String id) =>
        tester.getTopLeft(find.text('#${id.toUpperCase()}')).dy;
    void expectOrder(List<String> order) {
      for (var i = 1; i < order.length; i++) {
        expect(
          rowOf(order[i - 1]),
          lessThan(rowOf(order[i])),
          reason: '${order[i - 1]} before ${order[i]}',
        );
      }
    }

    expectOrder([
      'new-low',
      'new-med',
      'crit-a',
      'crit-b',
      'high-a',
      'med-old',
      'low-a',
    ]);

    // Its review starts: by priority now, after the older Medium.
    await reports.transitionStatus(
      reportId: 'new-med',
      to: ReportStatus.underReview,
      actor: const AuditActor(id: 'admin-1', name: 'GSU Administrator'),
    );
    await tester.pumpAndSettle();

    expectOrder([
      'new-low',
      'crit-a',
      'crit-b',
      'high-a',
      'med-old',
      'new-med',
      'low-a',
    ]);
  });

  testWidgets('a column the administrator sorts by orders new reports '
      'with the rest', (tester) async {
    await pump(tester, [
      report(id: 'a-new', title: 'New', filedAfter: const Duration(hours: 5)),
      report(id: 'b-old', title: 'Reviewed', status: ReportStatus.underReview),
    ]);

    await tester.tap(find.text('Date submitted').first);
    await tester.pumpAndSettle();

    expect(
      tester.getTopLeft(find.text('#B-OLD')).dy,
      lessThan(tester.getTopLeft(find.text('#A-NEW')).dy),
    );
  });
}
