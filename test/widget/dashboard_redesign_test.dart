import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/features/dashboard_redesign/app_theme.dart';
import 'package:gsuhub/features/dashboard_redesign/dashboard_screen.dart';
import 'package:gsuhub/features/dashboard_redesign/insights_section.dart';
import 'package:gsuhub/features/dashboard_redesign/team_section.dart';

/// The dashboard redesign (2026-12-12), frontend only: it lays out without
/// overflow at every width, in both themes, and its controls work.
void main() {
  Future<void> pump(
    WidgetTester tester, {
    required double width,
    bool dark = false,
  }) async {
    tester.view
      ..physicalSize = Size(width, 2400)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: dark ? DashboardTheme.dark : DashboardTheme.light,
        home: const DashboardScreen(),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final width in [1440.0, 1100.0, 900.0, 700.0, 390.0]) {
    for (final dark in [false, true]) {
      testWidgets(
        'lays out at ${width.toInt()}px, ${dark ? 'dark' : 'light'}',
        (tester) async {
          await pump(tester, width: width, dark: dark);
          expect(tester.takeException(), isNull);
          expect(find.text('Needs attention'), findsOneWidget);
          expect(find.text('Recent activity'), findsOneWidget);
        },
      );
    }
  }

  testWidgets('two columns from 1100px: the team beside needs attention', (
    tester,
  ) async {
    await pump(tester, width: 1300);
    final attention = tester.getTopLeft(find.text('Needs attention'));
    final team = tester.getTopLeft(find.byType(TeamSection));
    expect(team.dx, greaterThan(attention.dx + 300));
  });

  testWidgets('narrower, one section above the next', (tester) async {
    await pump(tester, width: 1000);
    final attention = tester.getTopLeft(find.text('Needs attention'));
    final team = tester.getTopLeft(find.byType(TeamSection));
    expect(team.dy, greaterThan(attention.dy));
    expect(find.text('Assigned to'), findsOneWidget);
  });

  testWidgets('a phone width shows lists, not table headers', (tester) async {
    await pump(tester, width: 390);
    expect(find.text('Assigned to'), findsNothing);
  });

  testWidgets('the filter narrows needs attention', (tester) async {
    await pump(tester, width: 1300);
    expect(find.text('Overdue 3'), findsOneWidget);
    expect(find.text('Loose railing on the third-floor balcony'), findsWidgets);
    await tester.tap(find.text('Overdue 3'));
    await tester.pumpAndSettle();
    final section = find.ancestor(
      of: find.text('Overdue 3'),
      matching: find.byWidgetPredicate(
        (w) => w.runtimeType.toString() == 'NeedsAttentionSection',
      ),
    );
    expect(
      find.descendant(
        of: section,
        matching: find.text('Loose railing on the third-floor balcony'),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: section,
        matching: find.text('Ceiling leak above the second-floor stairwell'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('insights: tabs, empty rows on request, excluded explained', (
    tester,
  ) async {
    await pump(tester, width: 1300);
    final insights = find.byType(InsightsSection);
    Finder inInsights(Finder f) => find.descendant(of: insights, matching: f);

    expect(inInsights(find.text('Overdue')), findsNothing);
    await tester.tap(inInsights(find.byType(Switch)));
    await tester.pumpAndSettle();
    expect(inInsights(find.text('Overdue')), findsOneWidget);

    await tester.tap(inInsights(find.text('Category')));
    await tester.pumpAndSettle();
    expect(inInsights(find.text('Show empty categories')), findsOneWidget);
    expect(inInsights(find.text('Grounds')), findsOneWidget);

    expect(
      find.byTooltip(
        'Rejected and duplicate reports are left out of these counts: '
        '2 rejected, 1 duplicate.',
      ),
      findsOneWidget,
    );
  });
}
