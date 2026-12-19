import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/constants/damage_categories.dart';
import 'package:gsuhub/core/enums/account_status.dart';
import 'package:gsuhub/core/enums/personnel_availability.dart';
import 'package:gsuhub/core/enums/user_role.dart';
import 'package:gsuhub/core/errors/failures.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/features/inventory/presentation/desktop/inventory_desk_parts.dart';
import 'package:gsuhub/features/user_management/data/models/app_user.dart';
import 'package:gsuhub/features/user_management/presentation/personnel_screen.dart';
import 'package:gsuhub/shells/admin/dashboard/kpi_tile.dart';
import 'package:gsuhub/shells/admin/dashboard/status_chip.dart';

import '../support/fake_admin_backend.dart';

/// Maintenance Personnel (Objective 2.C; Figma `200:4316`).
void main() {
  AppUser staff(
    String id,
    String name, {
    DamageCategory specialization = DamageCategory.electrical,
    int activeTaskCount = 0,
    PersonnelAvailability availability = PersonnelAvailability.available,
    AccountStatus accountStatus = AccountStatus.active,
  }) => AppUser(
    id: id,
    fullName: name,
    email: '$id@dorsu.edu.ph',
    role: UserRole.maintenancePersonnel,
    accountStatus: accountStatus,
    specialization: specialization,
    availability: availability,
    activeTaskCount: activeTaskCount,
    createdAt: DateTime.utc(2026, 9),
    updatedAt: DateTime.utc(2026, 9),
  );

  final roster = [
    staff('p1', 'Marcus Wright', activeTaskCount: 2),
    staff('p2', 'Juan Luna', specialization: DamageCategory.plumbing),
    staff(
      'p3',
      'Pedro Reyes',
      specialization: DamageCategory.carpentry,
      availability: PersonnelAvailability.onLeave,
    ),
    // Deactivated: not part of the working roster.
    staff('p4', 'Carlo Bato', accountStatus: AccountStatus.inactive),
  ];

  Future<FakeUserRepository> pump(
    WidgetTester tester, {
    List<AppUser>? people,
    FakeAccountProvisioningService? provisioning,
    Size size = const Size(1800, 2400),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final users = FakeUserRepository(
      personnel: Result.success(people ?? roster),
      signedIn: fakeAdminUser,
    );
    await tester.pumpWidget(
      fakeAdminScope(
        userRepository: users,
        provisioning: provisioning,
        child: const MaterialApp(home: Scaffold(body: PersonnelScreen())),
      ),
    );
    await tester.pumpAndSettle();
    return users;
  }

  group('roster', () {
    testWidgets('counts only active accounts, by live status', (tester) async {
      await pump(tester);

      // Three active: one busy, one available, one on leave.
      Finder tile(String label) => find.widgetWithText(KpiTile, label);
      expect(
        find.descendant(of: tile('Total staff'), matching: find.text('3')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: tile('Busy'), matching: find.text('1')),
        findsOneWidget,
      );
      expect(find.text('Carlo Bato'), findsNothing);
    });

    testWidgets('reads busy from workload and leave from the account', (
      tester,
    ) async {
      await pump(tester);

      Finder chip(String label) => find.widgetWithText(ToneChip, label);
      expect(chip('Busy'), findsOneWidget); // Marcus: 2 active jobs
      expect(chip('Available'), findsOneWidget); // Juan
      expect(chip('On leave'), findsOneWidget); // Pedro
    });

    testWidgets('shows each trade by name', (tester) async {
      await pump(tester);

      expect(find.text('Electrical'), findsOneWidget);
      expect(find.text('Plumbing'), findsOneWidget);
      expect(find.text('Carpentry'), findsOneWidget);
    });

    testWidgets('uses a readable type scale in the roster', (tester) async {
      await pump(tester);

      final header = tester.widget<Text>(find.text('Personnel')).style!;
      expect(header.fontSize, greaterThanOrEqualTo(13));
      expect(header.fontWeight, FontWeight.w600);
      final name = tester.widget<Text>(find.text('Marcus Wright')).style!;
      expect(name.fontSize, greaterThanOrEqualTo(14));
      expect(name.fontWeight, FontWeight.w600);
      expect(
        tester.widget<Text>(find.text('ID: P1')).style!.fontSize,
        greaterThanOrEqualTo(13),
      );
    });

    testWidgets('someone on leave cannot be sent to assignment', (
      tester,
    ) async {
      await pump(tester);

      final buttons = tester
          .widgetList<FilledButton>(
            find.widgetWithText(FilledButton, 'Assign task'),
          )
          .toList();
      expect(buttons, hasLength(3));
      expect(buttons.where((b) => b.onPressed == null), hasLength(1));
      expect(find.byIcon(Icons.add_task_rounded), findsNWidgets(3));
      expect(
        buttons.first.style!.minimumSize!.resolve({})!.height,
        greaterThanOrEqualTo(32),
      );
    });
  });

  group('filters', () {
    testWidgets('uses standard-sized search and status controls', (
      tester,
    ) async {
      await pump(tester);

      final search = find.byKey(const ValueKey('personnel-search'));
      expect(tester.getSize(search).height, lessThanOrEqualTo(48));
      final field = find.descendant(
        of: search,
        matching: find.byType(TextField),
      );
      expect(
        tester.widget<TextField>(field).style!.fontSize,
        greaterThanOrEqualTo(14),
      );
      expect(
        tester
            .getSize(find.byKey(const ValueKey('personnel-filter-strip')))
            .height,
        lessThanOrEqualTo(72),
      );
    });

    testWidgets('keeps the search bar compact at tablet widths', (
      tester,
    ) async {
      await pump(tester, size: const Size(740, 1800));

      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byKey(const ValueKey('personnel-search'))).width,
        lessThanOrEqualTo(320),
      );
    });

    testWidgets('search matches a name or a trade', (tester) async {
      await pump(tester);

      await tester.enterText(find.byType(TextField), 'plumb');
      await tester.pumpAndSettle();

      expect(find.text('Juan Luna'), findsOneWidget);
      expect(find.text('Marcus Wright'), findsNothing);
    });

    testWidgets('availability narrows to one status and back', (tester) async {
      await pump(tester);

      await tester.tap(find.widgetWithText(InventoryFilterPill, 'Busy'));
      await tester.pumpAndSettle();

      expect(find.text('Marcus Wright'), findsOneWidget);
      expect(find.text('Juan Luna'), findsNothing);

      // "All" clears the filter again.
      await tester.tap(find.widgetWithText(InventoryFilterPill, 'All'));
      await tester.pumpAndSettle();

      expect(find.text('Juan Luna'), findsOneWidget);
    });

    testWidgets('a key number narrows the roster to what it counts', (
      tester,
    ) async {
      await pump(tester);

      await tester.tap(find.text('On leave').first);
      await tester.pumpAndSettle();

      expect(find.text('Pedro Reyes'), findsOneWidget);
      expect(find.text('Marcus Wright'), findsNothing);
    });

    testWidgets('the trade menu narrows to one trade', (tester) async {
      await pump(tester);

      await tester.tap(find.widgetWithText(OutlinedButton, 'Trade: All'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(MenuItemButton, 'Plumbing'));
      await tester.pumpAndSettle();

      expect(find.text('Juan Luna'), findsOneWidget);
      expect(find.text('Marcus Wright'), findsNothing);
      expect(find.text('Trade: Plumbing'), findsOneWidget);
    });
  });

  group('adding personnel', () {
    Future<void> fillForm(WidgetTester tester) async {
      await tester.tap(find.text('Add personnel'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Full name'),
        'Rosa Villanueva',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email'),
        'rosa@dorsu.edu.ph',
      );
      await tester.tap(find.byKey(const ValueKey('account-specialization')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Structural').last);
      await tester.pumpAndSettle();
    }

    testWidgets('create form fits a standard laptop-height viewport', (
      tester,
    ) async {
      await pump(tester, size: const Size(1024, 768));

      await tester.tap(find.text('Add personnel'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      // One name for the button and the form it opens (2026-12-16).
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Add personnel'),
        ),
        findsOneWidget,
      );
      expect(find.text('Create account'), findsOneWidget);
    });

    testWidgets(
      'specialization menu stays close and starts at its first item',
      (tester) async {
        await pump(tester);
        await tester.tap(find.text('Add personnel'));
        await tester.pumpAndSettle();

        final field = find.byKey(const ValueKey('account-specialization'));
        await tester.tap(field);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Plumbing').last);
        await tester.pumpAndSettle();
        await tester.tap(field);
        await tester.pumpAndSettle();

        final fieldRect = tester.getRect(field);
        final electrical = tester.getRect(find.text('Electrical').last);
        final plumbing = tester.getRect(find.text('Plumbing').last);
        expect(electrical.top, greaterThanOrEqualTo(fieldRect.bottom));
        expect(electrical.top - fieldRect.bottom, lessThanOrEqualTo(24));
        expect(electrical.top, lessThan(plumbing.top));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('department menu opens beneath its field, not helper text', (
      tester,
    ) async {
      await pump(tester);
      await tester.tap(find.text('Add personnel'));
      await tester.pumpAndSettle();

      final field = find.byKey(const ValueKey('account-department'));
      await tester.tap(field);
      await tester.pumpAndSettle();

      final input = find.descendant(
        of: field,
        matching: find.byType(InputDecorator),
      );
      final inputBottom = tester.getRect(input).bottom;
      final noneOption = tester.getRect(find.text('None').last);
      expect(noneOption.top, greaterThanOrEqualTo(inputBottom));
      expect(noneOption.top - inputBottom, lessThanOrEqualTo(24));
      expect(tester.takeException(), isNull);
    });

    testWidgets('creates a maintenance account with the chosen trade', (
      tester,
    ) async {
      final provisioning = FakeAccountProvisioningService();
      final users = await pump(tester, provisioning: provisioning);

      await fillForm(tester);
      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();

      expect(provisioning.emails, ['rosa@dorsu.edu.ph']);
      final created = users.created.single;
      expect(created.id, 'new-uid');
      expect(created.role, UserRole.maintenancePersonnel);
      expect(created.specialization, DamageCategory.structural);
      expect(
        find.textContaining('A link to set their password'),
        findsOneWidget,
      );
    });

    testWidgets('a refusal stays in the dialog with the input kept', (
      tester,
    ) async {
      final provisioning = FakeAccountProvisioningService(
        refusal: const ValidationFailure(
          'An account already exists for that email address.',
        ),
      );
      final users = await pump(tester, provisioning: provisioning);

      await fillForm(tester);
      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();

      expect(
        find.text('An account already exists for that email address.'),
        findsOneWidget,
      );
      expect(find.text('Rosa Villanueva'), findsOneWidget);
      expect(users.created, isEmpty);
    });

    testWidgets('requires a trade before creating', (tester) async {
      final users = await pump(tester);

      await tester.tap(find.text('Add personnel'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Full name'),
        'Rosa Villanueva',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email'),
        'rosa@dorsu.edu.ph',
      );
      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();

      expect(find.text('Choose the trade they work in.'), findsOneWidget);
      expect(users.created, isEmpty);
    });
  });

  testWidgets('says so when there is nobody yet', (tester) async {
    await pump(tester, people: const []);

    expect(find.textContaining('No utility personnel yet'), findsOneWidget);
  });
}
