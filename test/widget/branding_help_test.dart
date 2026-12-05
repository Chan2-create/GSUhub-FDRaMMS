import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gsuhub/core/routing/app_router.dart';
import 'package:gsuhub/core/routing/route_guards.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/features/help/presentation/requestor_help_screen.dart';
import 'package:gsuhub/features/settings/data/models/support_contact.dart';
import 'package:gsuhub/shells/admin/admin_shell.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_admin_backend.dart';
import '../support/fake_config_repository.dart';

/// Phase 1 of the 2026-12-02 brief: the browser tab's title, the footer,
/// the support contact, and Help for administrators.
void main() {
  group('the browser tab', () {
    test('names the page, then the app', () {
      expect(
        AdminShell.tabTitleFor(RoutePaths.adminReports),
        'Damage Reports · GSUhub Admin',
      );
      expect(
        AdminShell.tabTitleFor(RoutePaths.adminHelp),
        'Help · GSUhub Admin',
      );
    });

    test('names the record on a report or work order page', () {
      expect(
        AdminShell.tabTitleFor(RoutePaths.adminReportDetailFor('rpt-0012')),
        'RPT-0012 · GSUhub Admin',
      );
      expect(
        AdminShell.tabTitleFor(RoutePaths.adminReportAssignmentFor('rpt-0012')),
        'RPT-0012 · GSUhub Admin',
      );
      expect(
        AdminShell.tabTitleFor(RoutePaths.adminWorkOrderDetailFor('wo-0003')),
        'WO-0003 · GSUhub Admin',
      );
    });
  });

  late GoRouter router;

  Future<FakeConfigRepository> pump(
    WidgetTester tester, {
    String start = RoutePaths.adminDashboard,
    SupportContact contact = SupportContact.empty,
    String? version,
  }) async {
    tester.view
      ..physicalSize = const Size(1600, 1200)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final config = FakeConfigRepository()..supportContact = contact;
    router = buildAppRouter(
      guard: const AppRouteGuard(user: fakeAdminUser),
      initialLocation: start,
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      fakeAdminScope(
        config: config,
        appVersion: version,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    return config;
  }

  group('the footer', () {
    testWidgets('shows the version, the university, and asks for a contact', (
      tester,
    ) async {
      final titles = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'SystemChrome.setApplicationSwitcherDescription') {
            titles.add((call.arguments as Map)['label'] as String);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      await pump(tester, version: '1.2.0 (build 6)');

      expect(find.text('GSUhub Admin v1.2.0 (build 6)'), findsOneWidget);
      expect(
        find.text('© Davao Oriental State University – General Services Unit'),
        findsOneWidget,
      );
      expect(titles.last, 'Dashboard · GSUhub Admin');

      await tester.tap(
        find.text('Support contact not set yet: add it in Settings'),
      );
      await tester.pumpAndSettle();
      expect(
        router.routerDelegate.currentConfiguration.uri.path,
        RoutePaths.adminSettings,
      );
      expect(titles.last, 'Settings · GSUhub Admin');
    });

    testWidgets('shows the contact once one is saved', (tester) async {
      await pump(
        tester,
        contact: const SupportContact(
          office: 'GSU Office',
          email: 'gsu@dorsu.example',
        ),
      );
      expect(
        find.text('Support: GSU Office · gsu@dorsu.example'),
        findsOneWidget,
      );
      // No version where the platform cannot be asked: no error either.
      expect(find.text('GSUhub Admin'), findsWidgets);
    });
  });

  testWidgets('Settings saves the support contact, checking the email', (
    tester,
  ) async {
    final config = await pump(tester, start: RoutePaths.adminSettings);
    final tab = find.text('Support contact').first;
    await tester.ensureVisible(tab);
    await tester.pumpAndSettle();
    await tester.tap(tab);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Office'),
      'GSU Office, Admin Building',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'not an address',
    );
    await tester.pump();
    expect(find.text('An email address needs an @.'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'gsu@dorsu.example',
    );
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Save changes'));
    await tester.pumpAndSettle();

    expect(
      config.savedSupportContacts.single,
      const SupportContact(
        office: 'GSU Office, Admin Building',
        email: 'gsu@dorsu.example',
      ),
    );
  });

  testWidgets('Help opens from the account menu with the console\'s guides', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.byTooltip('Account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Help'));
    await tester.pumpAndSettle();

    expect(
      router.routerDelegate.currentConfiguration.uri.path,
      RoutePaths.adminHelp,
    );
    for (final title in [
      'Reviewing and approving a report',
      'Assigning or scheduling the work',
      'Rescheduling or reassigning a work order',
      'Managing materials and tools',
      'Adding buildings and rooms',
      'Exporting reports',
      'Getting help',
    ]) {
      expect(find.text(title), findsOneWidget, reason: title);
    }
  });

  testWidgets('the faculty Help page shows the saved contact', (tester) async {
    final config = FakeConfigRepository()
      ..supportContact = const SupportContact(phone: '0912 345 6789');
    await tester.pumpWidget(
      fakeAdminScope(
        config: config,
        child: const MaterialApp(home: Scaffold(body: RequestorHelpScreen())),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Contacting GSU'), 200);
    await tester.pumpAndSettle();
    expect(find.textContaining('0912 345 6789'), findsOneWidget);
  });
}
