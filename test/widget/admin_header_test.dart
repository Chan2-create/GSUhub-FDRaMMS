import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gsuhub/core/constants/damage_categories.dart';
import 'package:gsuhub/core/enums/notification_type.dart';
import 'package:gsuhub/core/enums/priority_level.dart';
import 'package:gsuhub/core/enums/work_order_status.dart';
import 'package:gsuhub/core/errors/failures.dart';
import 'package:gsuhub/core/routing/app_router.dart';
import 'package:gsuhub/core/routing/route_guards.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/core/theme/shell_tokens.dart';
import 'package:gsuhub/core/utils/display_id.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/features/facilities/data/models/building.dart';
import 'package:gsuhub/features/notifications/data/models/app_notification.dart';
import 'package:gsuhub/features/work_orders/data/models/work_order.dart';
import 'package:gsuhub/shells/admin/global_search.dart';
import 'package:gsuhub/shells/admin/shell/sidebar_brand.dart';
import 'package:gsuhub/shells/admin/widgets/admin_sidebar.dart';
import 'package:gsuhub/shells/admin/widgets/admin_top_bar.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_admin_backend.dart';
import '../support/fake_notifications.dart' as notices;
import '../support/fake_requestor_app.dart';

/// The console's header, sidebar and inner pages (2026-12-01): the bell's
/// menu, breadcrumbs, Change password, folding the sidebar, and search.
void main() {
  late GoRouter router;

  AppNotification notice(String id, {bool isRead = false}) => AppNotification(
    id: id,
    recipientId: fakeAdminUser.uid,
    type: NotificationType.reportSubmitted,
    title: 'New report $id',
    body: 'Broken ceiling fan — Science Building.',
    isRead: isRead,
    readAt: isRead ? DateTime.now() : null,
    relatedEntityType: 'damage_reports',
    relatedEntityId: 'r-1',
    createdAt: DateTime.now().subtract(const Duration(minutes: 5)),
  );

  Future<({notices.FakeNotificationRepository notes, FakeAuthService auth})>
  pump(
    WidgetTester tester, {
    String start = RoutePaths.adminDashboard,
    List<AppNotification> feed = const [],
    double width = 1600,
  }) async {
    tester.view
      ..physicalSize = Size(width, 1200)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final notes = notices.FakeNotificationRepository(feed);
    addTearDown(notes.dispose);
    final auth = FakeAuthService(user: fakeAdminUser);
    router = buildAppRouter(
      guard: const AppRouteGuard(user: fakeAdminUser),
      initialLocation: start,
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      fakeAdminScope(
        authService: auth,
        notificationRepository: notes,
        reports: Result.success([fakeMyReport('r-1')]),
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    return (notes: notes, auth: auth);
  }

  String where() => router.routerDelegate.currentConfiguration.uri.toString();

  /// The top bar's notification control.
  Finder inTopBar(Finder finder) =>
      find.descendant(of: find.byType(AdminTopBar), matching: finder);

  group('the bell', () {
    testWidgets('opens the latest, marks them all read, and leads to all', (
      tester,
    ) async {
      final (:notes, auth: _) = await pump(
        tester,
        feed: [notice('a'), notice('b', isRead: true)],
      );

      await tester.tap(inTopBar(find.byTooltip('1 unread notification')));
      await tester.pumpAndSettle();
      expect(find.text('New report a'), findsOneWidget);
      expect(find.text('New report b'), findsOneWidget);

      await tester.tap(find.text('Mark all as read'));
      await tester.pumpAndSettle();
      expect(notes.markAllCalls, 1);
      expect(find.text('All notifications marked as read.'), findsOneWidget);

      await tester.tap(find.byKey(const Key('bell-view-all')));
      await tester.pumpAndSettle();
      expect(where(), RoutePaths.adminNotifications);
    });

    testWidgets('a notice opens what it is about', (tester) async {
      await pump(tester, feed: [notice('a')]);
      await tester.tap(inTopBar(find.byTooltip('1 unread notification')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('New report a'));
      await tester.pumpAndSettle();
      expect(where(), RoutePaths.adminReportDetailFor('r-1'));
    });
  });

  testWidgets('a report page says where it is, and each step links back', (
    tester,
  ) async {
    await pump(tester, start: RoutePaths.adminReportDetailFor('r-1'));
    expect(find.text(DisplayId.report('r-1')), findsWidgets);

    await tester.tap(find.widgetWithText(TextButton, 'Damage Reports'));
    await tester.pumpAndSettle();
    expect(where(), RoutePaths.adminReports);
  });

  group('Change password', () {
    Future<void> open(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Change password'));
      await tester.pumpAndSettle();
    }

    testWidgets('checks the new password as it is typed, twice', (
      tester,
    ) async {
      final (notes: _, :auth) = await pump(tester);
      await open(tester);

      await tester.enterText(
        find.byKey(const ValueKey('current-password')),
        'Old#Pass1',
      );
      await tester.enterText(
        find.byKey(const ValueKey('new-password')),
        'short',
      );
      await tester.pump();
      expect(find.textContaining('Your password still needs'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('new-password')),
        'New#Pass2',
      );
      await tester.enterText(
        find.byKey(const ValueKey('repeat-password')),
        'New#Pass3',
      );
      await tester.pump();
      expect(find.text('The two new passwords do not match.'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('repeat-password')),
        'New#Pass2',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Change password'));
      await tester.pumpAndSettle();

      expect(auth.passwordChanges, [('Old#Pass1', 'New#Pass2')]);
      expect(find.textContaining('Password changed.'), findsOneWidget);
    });

    testWidgets('a wrong current password says so and changes nothing', (
      tester,
    ) async {
      final (notes: _, :auth) = await pump(tester);
      auth.changePasswordResult = const Result.failure(
        PermissionFailure('Your current password is not right. Try again.'),
      );
      await open(tester);
      await tester.enterText(
        find.byKey(const ValueKey('current-password')),
        'Wrong#1aa',
      );
      await tester.enterText(
        find.byKey(const ValueKey('new-password')),
        'New#Pass2',
      );
      await tester.enterText(
        find.byKey(const ValueKey('repeat-password')),
        'New#Pass2',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Change password'));
      await tester.pumpAndSettle();

      expect(
        find.text('Your current password is not right. Try again.'),
        findsOneWidget,
      );
      expect(find.text('Change password'), findsWidgets);
    });
  });

  testWidgets('the sidebar folds to its icons, and opens again', (
    tester,
  ) async {
    await pump(tester);
    double width() => tester.getSize(find.byType(AdminSidebar)).width;
    expect(
      find.image(const AssetImage(SidebarBrand.wordmarkAsset)),
      findsOneWidget,
    );
    expect(width(), AdminSidebar.width);

    await tester.tap(find.byTooltip('Collapse the sidebar'));
    await tester.pumpAndSettle();
    expect(
      find.image(const AssetImage(SidebarBrand.wordmarkAsset)),
      findsNothing,
    );
    expect(find.byTooltip('Expand the sidebar'), findsOneWidget);
    expect(width(), AdminSidebar.railWidth);

    await tester.tap(find.byTooltip('Expand the sidebar'));
    await tester.pumpAndSettle();
    expect(
      find.image(const AssetImage(SidebarBrand.wordmarkAsset)),
      findsOneWidget,
    );
    expect(width(), AdminSidebar.width);
  });

  testWidgets('the sidebar has no account footer', (tester) async {
    await pump(tester);
    expect(
      find.byWidgetPredicate(
        (w) => w is Tooltip && w.message?.contains(fakeAdminUser.email) == true,
      ),
      findsNothing,
    );
  });

  group('search', () {
    testWidgets('results open below the visible header search field', (
      tester,
    ) async {
      await pump(tester);

      final searchBar = find.byKey(const ValueKey('admin-global-search-bar'));
      await tester.tap(searchBar);
      await tester.pumpAndSettle();

      expect(searchBar, findsOneWidget);
      final note = find.textContaining('Type at least two letters');
      expect(note, findsOneWidget);
      expect(
        tester.getTopLeft(note).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(searchBar).dy),
      );
    });

    // Since 2026-12-04 the answers open in a panel wider than the field,
    // under it.
    testWidgets('desktop results open in a panel under the field', (
      tester,
    ) async {
      await pump(tester);

      final searchBar = find.byKey(const ValueKey('admin-global-search-bar'));
      await tester.enterText(searchBar, 'r-1');
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();

      final groupHeader = find.byKey(
        const ValueKey('admin-global-search-group-reports'),
      );
      expect(
        tester.getSize(groupHeader).width,
        closeTo(BarMetrics.searchPanelWidth, 1e-6),
      );
      expect(
        tester.getTopLeft(groupHeader).dy,
        greaterThan(tester.getBottomLeft(searchBar).dy),
      );
      expect(find.text('Reports'), findsOneWidget);
    });

    testWidgets('mobile results leave the search trigger visible', (
      tester,
    ) async {
      await pump(tester, width: 390);

      final searchTrigger = find.byKey(
        const ValueKey('admin-global-search-trigger'),
      );
      await tester.tap(searchTrigger);
      await tester.pumpAndSettle();

      expect(searchTrigger, findsOneWidget);
      // The field is at the head of the panel.
      expect(find.byType(TextField), findsOneWidget);
      expect(find.textContaining('Type at least two letters'), findsOneWidget);
    });

    final report = fakeMyReport(
      'r-7',
      location: 'Gymnasium, Court 1',
      title: 'Broken hoop',
    );
    final workOrder = WorkOrder(
      id: 'wo-4',
      reportIds: const ['r-7'],
      title: 'Fix the hoop',
      description: 'x',
      category: DamageCategory.structural,
      priority: PriorityLevel.medium,
      status: WorkOrderStatus.pending,
      assignedPersonnelIds: const ['p-1'],
      facilityName: 'Gymnasium',
      createdBy: 'admin-1',
      createdAt: DateTime.utc(2026, 11),
      updatedAt: DateTime.utc(2026, 11),
    );
    final building = Building(
      id: 'b-gym',
      name: 'Gymnasium',
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );

    List<SearchHit> search(String q) => searchConsole(
      q,
      reports: [report],
      workOrders: [workOrder],
      buildings: [building],
      personnel: [fakePersonnel(id: 'p-1', fullName: 'Ana Reyes')],
    );

    test('finds reports, work orders and buildings by place, grouped', () {
      final hits = search('gymnas');
      expect(hits.map((h) => h.group), [
        SearchGroup.reports,
        SearchGroup.workOrders,
        SearchGroup.buildings,
      ]);
      expect(hits[0].path, RoutePaths.adminReportDetailFor('r-7'));
      expect(hits[1].path, RoutePaths.adminWorkOrderDetailFor('wo-4'));
      expect(hits[2].path, RoutePaths.adminReportsWith({'building': 'b-gym'}));
    });

    test('finds by number and by person', () {
      expect(
        search(DisplayId.workOrder('wo-4')).single.group,
        SearchGroup.workOrders,
      );
      final people = search('ana reyes');
      expect(people.single.group, SearchGroup.people);
      expect(people.single.personnelSearch, 'Ana Reyes');
      final reporter = search('maria')
          .where((h) => h.group == SearchGroup.people);
      expect(
        reporter.single.path,
        RoutePaths.adminReportsWith({'q': 'Maria Santos'}),
      );
    });

    test('one letter is not a search', () {
      expect(search('g'), isEmpty);
    });
  });
}
