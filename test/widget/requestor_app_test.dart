import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/constants/damage_categories.dart';
import 'package:gsuhub/core/enums/repair_confirmation.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/core/errors/failures.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/core/services/connectivity_service.dart';
import 'package:gsuhub/core/theme/mobile_theme_choice.dart';
import 'package:gsuhub/core/widgets/photo_thumbnail.dart';
import 'package:gsuhub/features/auth/presentation/widgets/terms_notice.dart';
import 'package:gsuhub/features/damage_reports/data/models/damage_report.dart';
import 'package:gsuhub/features/dashboard/presentation/widgets/recent_reports.dart';
import 'package:gsuhub/shells/mobile/brand_header.dart';
import 'package:gsuhub/shells/mobile/floating_nav_bar.dart';
import 'package:gsuhub/shells/mobile/mobile_title_row.dart';

import '../support/fake_requestor_app.dart';

/// The faculty and staff app's home, My Reports and bottom bar (Figma
/// `170:2050`, `169:1251`, Objective 3.A), inside the real app and router.
void main() {
  /// The header's bell (a tab from 2026-11-26 until 2026-12-08).
  Finder bell() => find.byTooltip(RegExp('^Notifications'));

  /// Picks [choice] from the Feed's [caption] dropdown (2026-12-08).
  Future<void> pick(WidgetTester tester, String caption, String choice) async {
    await tester.tap(find.byTooltip(RegExp('^$caption: ')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(PopupMenuItem<int>, choice));
    await tester.pumpAndSettle();
  }

  /// A tab of the bottom bar, by its label.
  Finder tab(String label) => find.descendant(
    of: find.byType(FloatingNavBar),
    matching: find.text(label),
  );

  final now = DateTime.now();

  List<dynamic> history() => [
    fakeMyReport(
      'r-newest',
      location: 'AB Bldg, Room 101',
      submittedAt: now.subtract(const Duration(minutes: 20)),
    ),
    fakeMyReport(
      'r-second',
      status: ReportStatus.inProgress,
      location: 'Science Bldg, Lab 1',
      requestorCategory: DamageCategory.plumbing,
      submittedAt: now.subtract(const Duration(days: 1)),
    ),
    fakeMyReport(
      'r-third',
      status: ReportStatus.completed,
      location: 'IT Bldg, Networking Laboratory 1',
      requestorCategory: DamageCategory.carpentry,
      submittedAt: now.subtract(const Duration(days: 9)),
    ),
    fakeMyReport(
      'r-oldest',
      status: ReportStatus.closed,
      location: 'Main Library, Level 2',
      submittedAt: now.subtract(const Duration(days: 30)),
    ),
  ];

  RequestorHarness withHistory() => RequestorHarness(reports: history().cast());

  /// Inside Home's Recent reports, not the count tiles above (whose
  /// labels, "Pending" and "In Progress", are stage names too).
  Finder recent(Finder finder) =>
      find.descendant(of: find.byType(RecentReportsSection), matching: finder);

  /// Home's four count tiles, as a screen reader hears them.
  void expectCounts({
    required int pending,
    required int inProgress,
    required int forConfirmation,
    required int done,
  }) {
    for (final label in [
      '$pending Pending',
      '$inProgress In Progress',
      '$forConfirmation For Confirmation',
      '$done Completed',
    ]) {
      expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
    }
  }

  testWidgets('the header reaches screen readers, not only the page', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await RequestorHarness().pump(tester);

    // The page's route barrier hid everything above it in the shell's
    // column until the page area got a semantics container of its own.
    expect(find.bySemanticsLabel('GSUhub'), findsOneWidget);
    semantics.dispose();
  });

  group('home', () {
    testWidgets('greets the requestor by name, with their department', (
      tester,
    ) async {
      await withHistory().pump(tester);

      // The redesign's greeting (2026-12-07): first name, then the role
      // and department.
      expect(find.textContaining('Madayaw, Maria!'), findsOneWidget);
      expect(find.text('Faculty • College of Engineering'), findsOneWidget);
    });

    testWidgets('has no Submit Damage Report or My Reports tiles and no '
        'View All (2026-11-26)', (tester) async {
      await withHistory().pump(tester);

      expect(find.textContaining('Submit Damage'), findsNothing);
      expect(find.text('My Reports'), findsNothing);
      expect(find.text('View All'), findsNothing);
      expect(find.text('See all'), findsNothing);
    });

    testWidgets('without a department the role line is generic', (
      tester,
    ) async {
      await RequestorHarness(profile: fakeRequestorProfile(department: null))
          .pump(tester);

      expect(find.text('Faculty & Staff'), findsOneWidget);
    });

    testWidgets("counts the requestor's own reports by stage", (tester) async {
      final app = withHistory();
      await app.pump(tester);

      // Four tiles, each one button to a screen reader. Closed counts as
      // completed; completed but not yet confirmed waits for their answer.
      expectCounts(pending: 1, inProgress: 1, forConfirmation: 1, done: 1);
      // Only their own were asked for.
      expect(app.reports.reporterQueries.toSet(), {fakeRequestor.uid});
    });

    testWidgets('"Is it fixed?" opens the report that asks it (2026-12-16)', (
      tester,
    ) async {
      await withHistory().pump(tester);

      expect(find.text('Is it fixed?'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'View'));
      await tester.pumpAndSettle();

      expect(currentPath(tester), RoutePaths.staffReportDetailFor('r-third'));
      expect(find.text('Is it fixed?'), findsOneWidget);
      expect(find.text("It's fixed"), findsOneWidget);
    });

    testWidgets('lists the three most recent, newest first', (tester) async {
      await withHistory().pump(tester);

      final rows = [
        'AB Bldg, Room 101',
        'Science Bldg, Lab 1',
        'IT Bldg, Networking Laboratory 1',
      ];
      for (final row in rows) {
        expect(find.text(row), findsOneWidget, reason: row);
      }
      expect(find.text('Main Library, Level 2'), findsNothing);
      expect(
        tester.getTopLeft(find.text(rows[0])).dy,
        lessThan(tester.getTopLeft(find.text(rows[1])).dy),
      );
      expect(recent(find.text('20M AGO')), findsOneWidget);
      expect(recent(find.text('YESTERDAY')), findsOneWidget);
      // The stage in the faculty app's words, and the damage type.
      expect(recent(find.text('Pending')), findsOneWidget);
      expect(recent(find.text('In Progress')), findsOneWidget);
      expect(recent(find.text('Plumbing')), findsOneWidget);
    });

    testWidgets('a requestor with no reports is told how to file one', (
      tester,
    ) async {
      await RequestorHarness().pump(tester);

      expect(find.textContaining('No reports yet'), findsOneWidget);
      expectCounts(pending: 0, inProgress: 0, forConfirmation: 0, done: 0);
    });

    testWidgets('a failed read says so and can be retried', (tester) async {
      final app = withHistory();
      app.reports.failure = const NetworkFailure('Cannot reach the server.');
      await app.pump(tester);

      expect(find.textContaining('Cannot reach the server.'), findsOneWidget);

      app.reports.failure = null;
      await tester.ensureVisible(find.text('Try again'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();

      expect(find.text('AB Bldg, Room 101'), findsOneWidget);
    });

    testWidgets('a recent report opens its details', (tester) async {
      await withHistory().pump(tester);

      // Below the counts: scrolled to first, as a thumb would.
      await tester.ensureVisible(find.text('AB Bldg, Room 101'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('AB Bldg, Room 101'));
      await tester.pumpAndSettle();

      expect(currentPath(tester), RoutePaths.staffReportDetailFor('r-newest'));
      expect(find.text('Report Details'), findsOneWidget);
      expect(find.text('Broken ceiling fan'), findsOneWidget);
    });
  });

  group('Feed (My Reports until 2026-12-08)', () {
    Future<RequestorHarness> open(WidgetTester tester) async {
      final app = withHistory();
      await app.pump(tester, start: RoutePaths.staffMyReports);
      return app;
    }

    Finder card(String location) => find.text(location);

    testWidgets("lists the requestor's reports under way; the finished one "
        'is on History', (tester) async {
      await open(tester);

      expect(find.widgetWithText(MobileTitleRow, 'Feed'), findsOneWidget);
      expect(find.text('Search your reports...'), findsOneWidget);
      final list = find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      );
      for (final location in [
        'AB Bldg, Room 101',
        'Science Bldg, Lab 1',
        'IT Bldg, Networking Laboratory 1',
      ]) {
        await tester.scrollUntilVisible(
          card(location),
          200,
          scrollable: list.first,
        );
        expect(card(location), findsOneWidget, reason: location);
      }
      // Closed once rated: on History, not the Feed.
      expect(card('Main Library, Level 2'), findsNothing);

      await tester.tap(tab('History'));
      await tester.pumpAndSettle();
      expect(currentPath(tester), RoutePaths.staffHistory);
      expect(find.widgetWithText(MobileTitleRow, 'History'), findsOneWidget);
      expect(card('Main Library, Level 2'), findsOneWidget);
      expect(card('AB Bldg, Room 101'), findsNothing);
      expect(card('IT Bldg, Networking Laboratory 1'), findsNothing);
    });

    testWidgets('the Status dropdown narrows the list', (tester) async {
      await open(tester);
      expect(find.byTooltip('Status: All'), findsOneWidget);

      await pick(tester, 'Status', 'Completed');
      expect(find.byTooltip('Status: Completed'), findsOneWidget);

      expect(card('AB Bldg, Room 101'), findsNothing);
      // Completed and waiting for its rating; the rated one is on History.
      expect(card('IT Bldg, Networking Laboratory 1'), findsOneWidget);
      expect(card('Main Library, Level 2'), findsNothing);

      await pick(tester, 'Status', 'All');
      expect(card('AB Bldg, Room 101'), findsOneWidget);
    });

    testWidgets('the Damage type dropdown narrows the list, with Status', (
      tester,
    ) async {
      await open(tester);

      await pick(tester, 'Damage type', 'Plumbing');
      expect(find.byTooltip('Damage type: Plumbing'), findsOneWidget);
      expect(card('Science Bldg, Lab 1'), findsOneWidget);
      expect(card('AB Bldg, Room 101'), findsNothing);
      expect(card('IT Bldg, Networking Laboratory 1'), findsNothing);

      // Both at once: plumbing still pending matches nothing.
      await pick(tester, 'Status', 'Pending');
      expect(find.textContaining('No reports match'), findsOneWidget);

      // Clear filters puts both back to All.
      await tester.tap(find.text('Clear filters'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Status: All'), findsOneWidget);
      expect(find.byTooltip('Damage type: All'), findsOneWidget);
      expect(card('AB Bldg, Room 101'), findsOneWidget);
    });

    testWidgets('the menus list All first, then every choice', (tester) async {
      await open(tester);

      await tester.tap(find.byTooltip('Damage type: All'));
      await tester.pumpAndSettle();
      expect(
        find.byType(PopupMenuItem<int>),
        findsNWidgets(DamageCategory.values.length + 1),
      );
      // Closed by choosing All again: nothing changes.
      await tester.tap(find.widgetWithText(PopupMenuItem<int>, 'All'));
      await tester.pumpAndSettle();
      expect(find.byType(PopupMenuItem<int>), findsNothing);

      await tester.tap(find.byTooltip('Status: All'));
      await tester.pumpAndSettle();
      for (final label in ['All', 'Pending', 'In Progress', 'Completed']) {
        expect(
          find.widgetWithText(PopupMenuItem<int>, label),
          findsOneWidget,
          reason: label,
        );
      }
    });

    testWidgets('the search narrows the list, and says when nothing matches', (
      tester,
    ) async {
      await open(tester);

      await tester.enterText(find.byType(TextField), 'networking');
      await tester.pumpAndSettle();
      expect(card('IT Bldg, Networking Laboratory 1'), findsOneWidget);
      expect(card('AB Bldg, Room 101'), findsNothing);

      await tester.enterText(find.byType(TextField), 'no such place');
      await tester.pumpAndSettle();
      expect(find.textContaining('No reports match'), findsOneWidget);
    });

    testWidgets('a card opens what was submitted, and back returns', (
      tester,
    ) async {
      await open(tester);

      await tester.tap(card('Science Bldg, Lab 1'));
      await tester.pumpAndSettle();

      expect(find.text('Report Details'), findsOneWidget);
      expect(find.text('Broken ceiling fan'), findsOneWidget);
      expect(
        find.text('The fan wobbles and sparks at the switch.'),
        findsOneWidget,
      );
      expect(find.text('High'), findsOneWidget);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(currentPath(tester), RoutePaths.staffMyReports);
    });
  });

  testWidgets("the device's Back from a report returns to My Reports", (
    tester,
  ) async {
    final app = withHistory();
    await app.pump(tester, start: RoutePaths.staffMyReports);
    await tester.tap(find.text('Science Bldg, Lab 1'));
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    // Not Home: the report sits on top of My Reports.
    expect(currentPath(tester), RoutePaths.staffMyReports);
  });

  group('live updates (3.B)', () {
    // r-newest as an administrator's move leaves it.
    void move(RequestorHarness app, ReportStatus status) => app.reports.put(
      fakeMyReport(
        'r-newest',
        status: status,
        location: 'AB Bldg, Room 101',
        submittedAt: now.subtract(const Duration(minutes: 20)),
      ),
    );

    testWidgets("an administrator's move reaches the home screen by itself", (
      tester,
    ) async {
      final app = withHistory();
      await app.pump(tester);
      expectCounts(pending: 1, inProgress: 1, forConfirmation: 1, done: 1);

      move(app, ReportStatus.inProgress);
      await tester.pumpAndSettle();

      expectCounts(pending: 0, inProgress: 2, forConfirmation: 1, done: 1);
      expect(recent(find.text('Pending')), findsNothing);
      expect(recent(find.text('In Progress')), findsNWidgets(2));
    });

    testWidgets('My Reports keeps its filter while a report moves out of it', (
      tester,
    ) async {
      final app = withHistory();
      await app.pump(tester, start: RoutePaths.staffMyReports);
      await pick(tester, 'Status', 'Pending');
      expect(find.text('AB Bldg, Room 101'), findsOneWidget);

      move(app, ReportStatus.completed);
      await tester.pumpAndSettle();

      expect(find.text('AB Bldg, Room 101'), findsNothing);
      expect(find.text('Science Bldg, Lab 1'), findsNothing);
      expect(find.textContaining('No reports match'), findsOneWidget);
    });

    testWidgets('says when the connection is lost, and when it is back', (
      tester,
    ) async {
      final app = withHistory();
      await app.pump(tester);
      expect(find.textContaining("You're offline"), findsNothing);

      app.connectivity.set(BackendReachability.offline);
      await tester.pumpAndSettle();
      expect(find.textContaining("You're offline"), findsOneWidget);
      // What was last loaded stays on screen: the counts, at the top (the
      // recent reports are further down the page since the redesign).
      expectCounts(pending: 1, inProgress: 1, forConfirmation: 1, done: 1);

      app.connectivity.set(BackendReachability.online);
      await tester.pumpAndSettle();
      expect(find.textContaining("You're offline"), findsNothing);
    });

    testWidgets('the listener closes when its screens are gone', (
      tester,
    ) async {
      final app = withHistory();
      await app.pump(tester);
      expect(app.reports.openListeners, 1);

      // Settings: no report on screen.
      await tester.tap(tab('Settings'));
      await tester.pumpAndSettle();
      expect(app.reports.openListeners, 0);

      await tester.tap(tab('Feed'));
      await tester.pumpAndSettle();
      expect(app.reports.openListeners, 1);

      await logOutFromSettings(tester);
      expect(app.reports.openListeners, 0);
    });
  });

  group('help (2026-11-26)', () {
    testWidgets("Settings' Help & FAQ opens Help, over Settings "
        '(2026-12-08)', (tester) async {
      await withHistory().pump(tester, start: RoutePaths.staffSettings);
      expect(find.byKey(BrandHeader.helpKey), findsNothing);

      await tester.tap(find.byKey(const ValueKey('settings-help')));
      await tester.pumpAndSettle();
      expect(currentPath(tester), RoutePaths.staffHelp);
      expect(find.text('Help'), findsOneWidget);

      // Back returns to the page beneath.
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(currentPath(tester), RoutePaths.staffSettings);
    });

    testWidgets('covers sending a report in its three steps, the statuses, '
        "scanning a room's QR code (back 2026-12-10) and GSU", (tester) async {
      await RequestorHarness().pump(tester, start: RoutePaths.staffHelp);

      final page = find.byType(Scrollable).first;
      Future<void> sees(Finder finder) async {
        await tester.scrollUntilVisible(finder, 200, scrollable: page);
        expect(finder, findsOneWidget);
      }

      await sees(find.text('Sending a damage report'));
      await sees(find.textContaining('Tap the gold +'));
      await sees(find.textContaining('Take a photo of the damage'));
      await sees(
        find.textContaining('Choose the classroom or office: the building'),
      );
      await sees(find.text('What each status means'));
      for (final status in const [
        'Pending',
        'Under Review',
        'Approved',
        'Scheduled',
        'Assigned',
        'In Progress',
        'Completed',
        'Rejected',
      ]) {
        await sees(
          find.textContaining(RegExp('^$status\\. '), findRichText: true),
        );
      }
      await sees(find.text("Scanning a room's QR code"));
      await sees(find.textContaining('Tap Scan room QR at the top'));
      await sees(find.textContaining('marked From QR scan'));
      await sees(find.text('Contacting GSU'));
      await sees(find.textContaining("GSU Administrator's Office"));
    });

    testWidgets('opened directly, Back goes Home', (tester) async {
      await RequestorHarness().pump(tester, start: RoutePaths.staffHelp);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(currentPath(tester), RoutePaths.staffHome);
    });
  });

  group('Feed cards (2026-12-08)', () {
    Future<void> feedOf(WidgetTester tester, DamageReport report) =>
        RequestorHarness(reports: [report])
            .pump(tester, start: RoutePaths.staffMyReports);

    testWidgets('show the number and date, status, title, place, type and '
        'the first photo', (tester) async {
      await feedOf(
        tester,
        fakeMyReport('rep-7', submittedAt: DateTime(2026, 12, 3, 9)).copyWith(
          photoUrls: [
            'https://example.test/a.jpg',
            'https://example.test/b.jpg',
          ],
        ),
      );

      expect(find.text('#REP-7 · Dec 3, 2026'), findsOneWidget);
      expect(find.text('Broken ceiling fan'), findsOneWidget);
      expect(find.text('Science Building, Laboratory 1'), findsOneWidget);
      expect(find.text('Electrical'), findsOneWidget);
      // One photo on the card, however many were sent.
      expect(find.byType(PhotoThumbnail), findsOneWidget);
      expect(
        tester
            .widget<PhotoThumbnail>(find.byType(PhotoThumbnail))
            .semanticLabel,
        'Photo 1 of 2',
      );
      // Nothing for GSU to say yet.
      expect(find.byIcon(Icons.info_outline_rounded), findsNothing);
    });

    testWidgets('with no photo, no photo space', (tester) async {
      await feedOf(tester, fakeMyReport('rep-1'));
      expect(find.byType(PhotoThumbnail), findsNothing);
    });

    testWidgets('a rescheduled report says the new date and why', (
      tester,
    ) async {
      await feedOf(
        tester,
        fakeMyReport('rep-1', status: ReportStatus.approved).copyWith(
          rescheduledTo: DateTime(2026, 12, 14, 8),
          rescheduleReason: 'No electrician is free this week.',
        ),
      );
      expect(find.text('GSU moved the work to Mon, Dec 14'), findsOneWidget);
      expect(find.text('No electrician is free this week.'), findsOneWidget);
    });

    testWidgets('a finished repair asks for the answer, then the rating', (
      tester,
    ) async {
      await feedOf(
        tester,
        fakeMyReport('rep-1', status: ReportStatus.completed),
      );
      expect(find.text('The work is done'), findsOneWidget);
    });

    testWidgets('confirmed fixed, it asks for the rating', (tester) async {
      await feedOf(
        tester,
        fakeMyReport('rep-1', status: ReportStatus.completed).copyWith(
          requestorConfirmation: RepairConfirmation.fixed,
          confirmedAt: DateTime(2026, 12, 5),
        ),
      );
      expect(find.text('Rate the repair'), findsOneWidget);
      expect(find.text('The work is done'), findsNothing);
    });
  });

  group('Settings (2026-12-08)', () {
    testWidgets('the terms open to read again, with Close and no I Agree', (
      tester,
    ) async {
      await withHistory().pump(tester, start: RoutePaths.staffSettings);

      await tester.tap(find.byKey(const ValueKey('settings-terms')));
      await tester.pumpAndSettle();
      expect(find.text(TermsNotice.title), findsWidgets);
      expect(find.text('I Agree'), findsNothing);

      await tester.tap(find.widgetWithText(TextButton, 'Close'));
      await tester.pumpAndSettle();
      expect(find.text('I Agree'), findsNothing);
      expect(currentPath(tester), RoutePaths.staffSettings);
    });

    testWidgets('Back goes Home', (tester) async {
      await withHistory().pump(tester, start: RoutePaths.staffSettings);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(currentPath(tester), RoutePaths.staffHome);
    });
  });

  group('History (2026-12-08)', () {
    testWidgets('a finished report shows how it ended and opens its page', (
      tester,
    ) async {
      await withHistory().pump(tester, start: RoutePaths.staffHistory);

      expect(find.text('Main Library, Level 2'), findsOneWidget);
      expect(find.textContaining('Finished '), findsOneWidget);

      await tester.tap(find.text('Main Library, Level 2'));
      await tester.pumpAndSettle();
      expect(find.text('Report Details'), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(currentPath(tester), RoutePaths.staffHistory);
    });

    testWidgets('with nothing finished, it says when reports arrive', (
      tester,
    ) async {
      await RequestorHarness(reports: [fakeMyReport('rep-1')])
          .pump(tester, start: RoutePaths.staffHistory);
      expect(find.textContaining('No finished reports yet'), findsOneWidget);
    });
  });

  group('bottom bar', () {
    testWidgets('switches between the four tabs, two each side of the + '
        '(2026-11-26)', (tester) async {
      await withHistory().pump(tester);

      // Home, Feed, [+], History, Settings (2026-12-08).
      final plus = tester.getCenter(find.byTooltip('Report damage')).dx;
      final xs = [
        for (final label in ['Home', 'Feed', 'History', 'Settings'])
          tester.getCenter(tab(label)).dx,
      ];
      expect(xs[0], lessThan(xs[1]));
      expect(xs[1], lessThan(plus));
      expect(xs[2], greaterThan(plus));
      expect(xs[3], greaterThan(xs[2]));

      await tester.tap(tab('Feed'));
      await tester.pumpAndSettle();
      expect(currentPath(tester), RoutePaths.staffMyReports);

      await tester.tap(tab('History'));
      await tester.pumpAndSettle();
      expect(currentPath(tester), RoutePaths.staffHistory);

      await tester.tap(tab('Settings'));
      await tester.pumpAndSettle();
      expect(currentPath(tester), RoutePaths.staffSettings);
      // Help, the theme, the terms, the version, and Logout.
      expect(find.byKey(const ValueKey('settings-help')), findsOneWidget);
      expect(find.byKey(const ValueKey('settings-terms')), findsOneWidget);
      expect(find.text(MobileThemeChoice.dark.label), findsOneWidget);
      expect(find.text('App version'), findsOneWidget);

      // The header: the bell opens the notifications, the avatar the
      // profile, each over the tab.
      await tester.tap(bell());
      await tester.pumpAndSettle();
      expect(currentPath(tester), RoutePaths.staffAlerts);
      expect(
        find.widgetWithText(MobileTitleRow, 'Notifications'),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(currentPath(tester), RoutePaths.staffSettings);

      await tester.tap(find.byKey(BrandHeader.profileKey));
      await tester.pumpAndSettle();
      expect(currentPath(tester), RoutePaths.staffProfile);
      // The profile: who they are, and what their account is.
      expect(find.text('Maria Santos'), findsOneWidget);
      expect(find.text('Faculty'), findsWidgets);
      expect(find.text('Active account'), findsOneWidget);

      await tester.tap(tab('Home'));
      await tester.pumpAndSettle();
      expect(currentPath(tester), RoutePaths.staffHome);
    });

    testWidgets('Back on another tab returns Home rather than leaving', (
      tester,
    ) async {
      await withHistory().pump(tester);
      await tester.tap(tab('Settings'));
      await tester.pumpAndSettle();

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(currentPath(tester), RoutePaths.staffHome);
    });

    testWidgets('Back from the notifications returns Home too', (tester) async {
      await withHistory().pump(tester);
      await tester.tap(bell());
      await tester.pumpAndSettle();
      expect(currentPath(tester), RoutePaths.staffAlerts);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(currentPath(tester), RoutePaths.staffHome);
    });

    testWidgets('Logout asks first, and Cancel keeps the session', (
      tester,
    ) async {
      await withHistory().pump(tester);

      await logOutFromSettings(tester, confirm: false);

      expect(find.text('Log out of GSUhub?'), findsNothing);
      expect(currentPath(tester), RoutePaths.staffSettings);
    });

    testWidgets('signing out returns to the staff sign-in', (tester) async {
      await withHistory().pump(tester);

      await logOutFromSettings(tester);

      expect(currentPath(tester), RoutePaths.staffLogin);
      expect(find.text('LOGIN TO DASHBOARD'), findsOneWidget);
    });

    testWidgets('the centre button opens the report form over the tabs', (
      tester,
    ) async {
      await withHistory().pump(tester);

      await tester.tap(find.byTooltip('Report damage'));
      await tester.pumpAndSettle();

      expect(currentPath(tester), RoutePaths.staffSubmitReport);
      // On the camera first (2026-12-08), with no bottom bar.
      expect(find.text('Take a photo of the damage'), findsOneWidget);
      expect(find.byType(FloatingNavBar), findsNothing);

      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(currentPath(tester), RoutePaths.staffHome);
    });
  });

  testWidgets('a report filed from the form is on the home screen after', (
    tester,
  ) async {
    final app = RequestorHarness();
    await app.pump(tester);
    expect(find.textContaining('No reports yet'), findsOneWidget);

    await tester.tap(find.byTooltip('Report damage'));
    await tester.pumpAndSettle();

    Future<void> tapVisible(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> choose(String current, String choice) async {
      await tapVisible(find.text(current));
      await tester.tap(find.text(choice).last);
      await tester.pumpAndSettle();
    }

    await reportToPlace(tester);
    await choose('Select Building', 'Engineering Building');
    await choose('Select Room', 'Room 203');
    await tapVisible(find.text('Submit Report'));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(currentPath(tester), RoutePaths.staffHome);
    expect(find.text('Engineering Building, Room 203'), findsOneWidget);
    expectCounts(pending: 1, inProgress: 0, forConfirmation: 0, done: 0);
  });
}
