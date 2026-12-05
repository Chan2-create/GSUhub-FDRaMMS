import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/constants/damage_categories.dart';
import 'package:gsuhub/core/enums/account_status.dart';
import 'package:gsuhub/core/enums/personnel_availability.dart';
import 'package:gsuhub/core/enums/user_role.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/features/inventory/presentation/desktop/inventory_desk_parts.dart';
import 'package:gsuhub/features/user_management/data/models/app_user.dart';
import 'package:gsuhub/features/user_management/presentation/user_accounts_screen.dart';
import 'package:gsuhub/shells/admin/dashboard/kpi_tile.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_admin_backend.dart';

/// User Accounts (Objective 2.C; Figma `89:4626`).
void main() {
  AppUser account(
    String id,
    String name,
    UserRole role, {
    AccountStatus status = AccountStatus.active,
    String? department,
    String? email,
  }) => AppUser(
    id: id,
    fullName: name,
    email: email ?? '$id@dorsu.edu.ph',
    role: role,
    accountStatus: status,
    department: department,
    specialization: role == UserRole.maintenancePersonnel
        ? DamageCategory.electrical
        : null,
    availability: role == UserRole.maintenancePersonnel
        ? PersonnelAvailability.available
        : null,
    createdAt: DateTime.utc(2026, 9, 12),
    updatedAt: DateTime.utc(2026, 9, 12),
  );

  final everyone = [
    // The signed-in administrator (fakeAdminUser's uid).
    account(fakeAdminUser.uid, 'Ramon Dela Cruz', UserRole.admin),
    account('faculty-1', 'Maria Santos', UserRole.requestor, department: 'CAS'),
    account('personnel-1', 'Juan Luna', UserRole.maintenancePersonnel),
    account(
      'personnel-2',
      'Carlo Bato',
      UserRole.maintenancePersonnel,
      status: AccountStatus.inactive,
    ),
  ];

  // Signed themselves up from the faculty and staff app (3.A).
  final request = account(
    'faculty-new',
    'Liza Mae Tan',
    UserRole.requestor,
    status: AccountStatus.pending,
  );

  Future<FakeUserRepository> pump(
    WidgetTester tester, {
    List<AppUser> extra = const [],
  }) async {
    tester.view
      ..physicalSize = const Size(1800, 2400)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final users = FakeUserRepository(
      personnel: const Result.success([]),
      accounts: Result.success([...everyone, ...extra]),
      signedIn: fakeAdminUser,
    );
    await tester.pumpWidget(
      fakeAdminScope(
        userRepository: users,
        child: const MaterialApp(home: Scaffold(body: UserAccountsScreen())),
      ),
    );
    await tester.pumpAndSettle();
    return users;
  }

  Finder inTable(Finder finder) =>
      find.descendant(of: find.byType(InventoryTable), matching: finder);

  testWidgets('lists every account with its role and status', (tester) async {
    await pump(tester);

    expect(find.text('Maria Santos'), findsOneWidget);
    expect(inTable(find.text('Faculty')), findsOneWidget);
    expect(inTable(find.text('Utility')), findsNWidgets(2));
    expect(inTable(find.text('Administrator')), findsOneWidget);
    expect(inTable(find.text('Inactive')), findsOneWidget);
    expect(inTable(find.text('Active')), findsNWidgets(3));
    // The signed-in account is marked, so nobody edits it by mistake.
    expect(find.text('Ramon Dela Cruz (you)'), findsOneWidget);
    // What each role and status means, under the table.
    expect(find.text('Roles and statuses'), findsOneWidget);
  });

  testWidgets('the key numbers count accounts, and say when a sign-up waits', (
    tester,
  ) async {
    await pump(tester, extra: [request]);

    String valueOf(String label) => tester
        .widget<Text>(
          find.descendant(
            of: find.widgetWithText(KpiTile, label),
            matching: find.byWidgetPredicate(
              (w) => w is Text && RegExp(r'^\d+$').hasMatch(w.data ?? ''),
            ),
          ),
        )
        .data!;
    expect(valueOf('Total accounts'), '5');
    expect(valueOf('Sign-up requests'), '1');
    expect(valueOf('Active'), '3');
    expect(valueOf('Inactive'), '1');
    expect(find.text('Waiting for approval'), findsOneWidget);
  });

  testWidgets('the redesigned pagination still advances between pages', (
    tester,
  ) async {
    await pump(
      tester,
      extra: [
        for (var index = 0; index < 7; index++)
          account('extra-$index', 'Extra User $index', UserRole.requestor),
      ],
    );

    expect(find.text('Showing 1–10 of 11 users'), findsOneWidget);
    expect(find.byTooltip('Next page'), findsOneWidget);
    await tester.tap(find.byTooltip('Next page'));
    await tester.pumpAndSettle();

    expect(find.text('Showing 11–11 of 11 users'), findsOneWidget);

    // More rows a page puts them all on one.
    await tester.tap(find.text('Rows: 10'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('25 per page'));
    await tester.pumpAndSettle();
    expect(find.text('Showing 1–11 of 11 users'), findsOneWidget);
  });

  testWidgets('a long email address is cut to its line, and shown in full on '
      'hover', (tester) async {
    const email = 'christianvillemasucolranque+faculty@gmail.com';
    await pump(
      tester,
      extra: [
        account(
          'faculty-long',
          'Christian Villanueva',
          UserRole.requestor,
          email: email,
        ),
      ],
    );

    tester.view.physicalSize = const Size(1200, 2400);
    await tester.pumpAndSettle();

    final emailText = tester.widget<Text>(find.text(email));
    expect(emailText.maxLines, 1);
    expect(emailText.overflow, TextOverflow.ellipsis);
    expect(
      find.ancestor(of: find.text(email), matching: find.byType(Tooltip)),
      findsOneWidget,
    );
  });

  testWidgets('long department names wrap and reveal their full text', (
    tester,
  ) async {
    const department = 'Faculty of Business and Management';
    await pump(
      tester,
      extra: [
        account(
          'faculty-department',
          'Maria Santos',
          UserRole.requestor,
          department: department,
        ),
      ],
    );

    tester.view.physicalSize = const Size(1200, 2400);
    await tester.pumpAndSettle();

    final departmentText = tester.widget<Text>(find.text(department));
    expect(departmentText.maxLines, 2);
    expect(
      find.ancestor(of: find.text(department), matching: find.byType(Tooltip)),
      findsOneWidget,
    );
  });

  testWidgets('a role pill filters by role, and pressed again shows all', (
    tester,
  ) async {
    await pump(tester);
    final faculty = find.widgetWithText(InventoryFilterPill, 'Faculty');

    await tester.tap(faculty);
    await tester.pumpAndSettle();

    expect(find.text('Maria Santos'), findsOneWidget);
    expect(find.text('Juan Luna'), findsNothing);
    expect(tester.widget<InventoryFilterPill>(faculty).selected, isTrue);

    await tester.tap(faculty);
    await tester.pumpAndSettle();
    expect(find.text('Juan Luna'), findsOneWidget);
  });

  testWidgets('search matches a name or an email', (tester) async {
    await pump(tester);

    await tester.enterText(find.byType(TextField), 'personnel-2@');
    await tester.pumpAndSettle();

    expect(find.text('Carlo Bato'), findsOneWidget);
    expect(find.text('Juan Luna'), findsNothing);
  });

  testWidgets('a search that matches nothing offers to clear it', (
    tester,
  ) async {
    await pump(tester);

    await tester.enterText(find.byType(TextField), 'nobody at all');
    await tester.pumpAndSettle();
    expect(find.textContaining('No accounts match'), findsOneWidget);

    await tester.tap(find.text('Clear filters'));
    await tester.pumpAndSettle();
    expect(find.text('Juan Luna'), findsOneWidget);
  });

  group('row menu', () {
    Future<void> openMenuFor(WidgetTester tester, String name) async {
      final row = find.ancestor(
        of: find.text(name),
        matching: find.byType(InventoryTableRow),
      );
      await tester.tap(
        find.descendant(of: row, matching: find.byTooltip('Account actions')),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('deactivating asks first, then records the change', (
      tester,
    ) async {
      final users = await pump(tester);

      await openMenuFor(tester, 'Juan Luna');
      await tester.tap(find.text('Deactivate'));
      await tester.pumpAndSettle();

      expect(find.text('Deactivate Juan Luna?'), findsOneWidget);
      expect(users.statusChanges, isEmpty);

      await tester.tap(find.widgetWithText(FilledButton, 'Deactivate'));
      await tester.pumpAndSettle();

      expect(users.statusChanges.single.uid, 'personnel-1');
      expect(users.statusChanges.single.status, AccountStatus.inactive);
      expect(find.text('Deactivated Juan Luna.'), findsOneWidget);
    });

    testWidgets('a sign-up request reads PENDING and can be approved', (
      tester,
    ) async {
      final users = await pump(tester, extra: [request]);

      expect(inTable(find.text('Pending')), findsOneWidget);
      expect(find.text('Signed up as Faculty'), findsOneWidget);

      await openMenuFor(tester, 'Liza Mae Tan');
      expect(find.text('Approve'), findsOneWidget);
      expect(find.text('Decline'), findsOneWidget);
      expect(find.text('Reactivate'), findsNothing);

      await tester.tap(find.text('Approve'));
      await tester.pumpAndSettle();
      expect(find.text('Approve Liza Mae Tan?'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Approve'));
      await tester.pumpAndSettle();

      expect(users.statusChanges.single.uid, 'faculty-new');
      expect(users.statusChanges.single.status, AccountStatus.active);
      expect(find.text('Approved Liza Mae Tan.'), findsOneWidget);
    });

    testWidgets('a sign-up request can be declined', (tester) async {
      final users = await pump(tester, extra: [request]);

      await openMenuFor(tester, 'Liza Mae Tan');
      await tester.tap(find.text('Decline'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Decline'));
      await tester.pumpAndSettle();

      expect(users.statusChanges.single.status, AccountStatus.inactive);
    });

    testWidgets('an inactive account can be reactivated', (tester) async {
      final users = await pump(tester);

      await openMenuFor(tester, 'Carlo Bato');
      await tester.tap(find.text('Reactivate'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Reactivate'));
      await tester.pumpAndSettle();

      expect(users.statusChanges.single.status, AccountStatus.active);
    });

    testWidgets('your own account cannot be deactivated', (tester) async {
      final users = await pump(tester);

      await openMenuFor(tester, 'Ramon Dela Cruz (you)');
      final item = tester.widget<MenuItemButton>(
        find.widgetWithText(MenuItemButton, 'Deactivate'),
      );

      expect(item.onPressed, isNull);
      expect(
        find.text('You cannot deactivate your own account.'),
        findsOneWidget,
      );
      expect(users.statusChanges, isEmpty);
    });

    testWidgets('editing saves the changed details', (tester) async {
      final users = await pump(tester);

      await openMenuFor(tester, 'Maria Santos');
      await tester.tap(find.text('Edit details'));
      await tester.pumpAndSettle();

      // Chosen from the list kept in Settings (2026-11-17).
      await tester.tap(find.byKey(const ValueKey('account-department')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Faculty of Business and Management').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();

      expect(
        users.updated.single.department,
        'Faculty of Business and Management',
      );
      expect(users.updated.single.email, 'faculty-1@dorsu.edu.ph');
      expect(find.text('Saved changes to Maria Santos.'), findsOneWidget);
    });

    testWidgets('a department from before the list stays a choice, marked, '
        'and is kept when something else is edited', (tester) async {
      final users = await pump(tester);

      await openMenuFor(tester, 'Maria Santos');
      await tester.tap(find.text('Edit details'));
      await tester.pumpAndSettle();

      expect(find.text('CAS (not on the list)'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Full name'),
        'Maria L. Santos',
      );
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();

      expect(users.updated.single.department, 'CAS');
      expect(users.updated.single.fullName, 'Maria L. Santos');
    });

    testWidgets('the mobile number is checked before saving', (tester) async {
      final users = await pump(tester);

      await openMenuFor(tester, 'Maria Santos');
      await tester.tap(find.text('Edit details'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Mobile number (optional)'),
        '12345',
      );
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Enter a Philippine mobile number'),
        findsOneWidget,
      );
      expect(users.updated, isEmpty);
    });

    testWidgets('changing a role says it signs the person out everywhere', (
      tester,
    ) async {
      await pump(tester);

      await openMenuFor(tester, 'Maria Santos');
      await tester.tap(find.text('Edit details'));
      await tester.pumpAndSettle();
      expect(find.textContaining('out on every device'), findsNothing);

      await tester.tap(find.text(UserRole.requestor.label).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(UserRole.maintenancePersonnel.label).last);
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Saving signs Maria Santos out on every device. They sign in again '
          'to use GSUhub as ${UserRole.maintenancePersonnel.label}.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('your own role is locked in the edit form', (tester) async {
      await pump(tester);

      await openMenuFor(tester, 'Ramon Dela Cruz (you)');
      await tester.tap(find.text('Edit details'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('cannot change your own role'),
        findsOneWidget,
      );
    });
  });
}
