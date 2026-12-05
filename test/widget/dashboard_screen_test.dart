import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/errors/failures.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/features/dashboard/presentation/dashboard_screen.dart';
import 'package:gsuhub/shells/admin/dashboard/kpi_tile.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_admin_backend.dart';

/// Dashboard states (Objective 2.A).
///
/// The standing UI rule is that every data-backed element shows loading,
/// empty and error states, and the seeded-versus-bare database is exactly
/// where that gets tested by hand and forgotten. These pin it down.
void main() {
  Future<void> pumpDashboard(
    WidgetTester tester, {
    bool failing = false,
  }) async {
    tester.view
      ..physicalSize = const Size(1440, 1400)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      fakeAdminScope(
        reports: failing
            ? const Result.failure(NetworkFailure('Cannot reach the server.'))
            : const Result.success([]),
        activity: failing
            ? const Result.failure(NetworkFailure('Cannot reach the server.'))
            : const Result.success([]),
        child: const MaterialApp(home: Scaffold(body: DashboardScreen())),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('empty database', () {
    testWidgets('renders empty states rather than looking broken', (
      tester,
    ) async {
      await pumpDashboard(tester);

      expect(
        find.text(
          'No damage reports in this period. Choose a longer period above.',
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          'No recorded activity yet. Actions on reports and work orders show here.',
        ),
        findsOneWidget,
      );
      // The charts are tabs of Insights since 2026-12-04.
      await tester.tap(find.byKey(const ValueKey('insights-tab-categories')));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'No reports to chart in this period. Choose a longer period above.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('insights-tab-priority')));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'No reports to count in this period. Choose a longer period above.',
        ),
        findsOneWidget,
      );
      // The queue (2026-12-04): nothing at all, then nothing overdue.
      expect(
        find.text('Nothing needs attention. Every report is moving.'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('attention-filter-overdue')));
      await tester.pumpAndSettle();
      expect(
        find.text('No overdue reports. Every open job is on schedule.'),
        findsOneWidget,
      );
      expect(
        find.text(
          'No active utility personnel. Approve their accounts in User Accounts.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('stat cards read zero, not a dash', (tester) async {
      await pumpDashboard(tester);

      // Zero reports is a fact about the database. A dash would say "we
      // could not read this", which is a different claim.
      // Total, Needs review and Stuck since 2026-12-01; statuses are tiles.
      final cards = tester.widgetList<KpiTile>(find.byType(KpiTile));
      expect(cards, hasLength(3));
      for (final card in cards) {
        expect(card.value, 0, reason: '${card.label} did not read zero');
        expect(card.hasError, isFalse);
      }
    });
  });

  group('backend failure', () {
    testWidgets('surfaces the failure instead of showing zeroes', (
      tester,
    ) async {
      await pumpDashboard(tester, failing: true);

      final cards = tester.widgetList<KpiTile>(find.byType(KpiTile));
      for (final card in cards) {
        expect(card.hasError, isTrue, reason: '${card.label} hid the error');
        expect(card.value, isNull);
      }
    });

    testWidgets('offers a retry on the failed panels', (tester) async {
      await pumpDashboard(tester, failing: true);

      expect(find.text('Try again'), findsWidgets);
      expect(find.textContaining('Cannot reach the server.'), findsWidgets);
    });
  });
}
