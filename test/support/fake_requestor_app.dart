import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gsuhub/app.dart';
import 'package:gsuhub/core/constants/damage_categories.dart';
import 'package:gsuhub/core/data/geo_coordinates.dart';
import 'package:gsuhub/core/di/repository_providers.dart';
import 'package:gsuhub/core/di/service_providers.dart';
import 'package:gsuhub/core/enums/account_status.dart';
import 'package:gsuhub/core/enums/priority_level.dart';
import 'package:gsuhub/core/enums/repair_confirmation.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/core/enums/user_role.dart';
import 'package:gsuhub/core/errors/failures.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/core/services/auth_service.dart';
import 'package:gsuhub/core/services/connectivity_service.dart';
import 'package:gsuhub/core/session/inactivity_monitor.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/features/audit/data/models/audit_actor.dart';
import 'package:gsuhub/features/damage_reports/data/models/damage_report.dart';
import 'package:gsuhub/features/damage_reports/data/models/report_submission.dart';
import 'package:gsuhub/features/damage_reports/data/models/report_work_details.dart';
import 'package:gsuhub/features/damage_reports/data/models/status_change.dart';
import 'package:gsuhub/features/damage_reports/presentation/submission/widgets/camera_step.dart';
import 'package:gsuhub/features/map_view/presentation/widgets/geo_tag_map.dart';
import 'package:gsuhub/features/notifications/data/models/app_notification.dart';
import 'package:gsuhub/features/qr_codes/presentation/qr_scanner_screen.dart';
import 'package:gsuhub/features/user_management/data/models/app_user.dart';
import 'package:gsuhub/features/user_management/data/repositories/user_repository.dart';
import 'package:gsuhub/shells/mobile/floating_nav_bar.dart';

import 'fake_config_repository.dart';
import 'fake_departments.dart';
import 'fake_feedback.dart';
import 'fake_live_sync.dart';
import 'fake_notifications.dart';
import 'fake_report_form_backend.dart';
import 'fake_session.dart';
import 'test_app_config.dart';

/// Stands up the faculty and staff app (Objective 3.A) without Firebase:
/// the real router, shell and screens, over an auth service whose session
/// can change and a report store that the form files into.

const fakeRequestor = AuthUser(
  uid: 'faculty-1',
  email: 'faculty@dorsu.edu.ph',
  role: UserRole.requestor,
);

/// The signed-in requestor's profile, as `users/faculty-1` would hold it.
AppUser fakeRequestorProfile({String? department = 'College of Engineering'}) =>
    AppUser(
      id: fakeRequestor.uid,
      fullName: 'Maria Santos',
      email: fakeRequestor.email,
      role: UserRole.requestor,
      accountStatus: AccountStatus.active,
      department: department,
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );

/// A report the requestor filed.
DamageReport fakeMyReport(
  String id, {
  ReportStatus status = ReportStatus.submitted,
  String location = 'Science Building, Laboratory 1',
  String title = 'Broken ceiling fan',
  DamageCategory? requestorCategory = DamageCategory.electrical,
  DateTime? submittedAt,
  String? rejectionReason,
  DamageCategory? category,
  PriorityLevel? officialPriority,
  String? reviewedBy,
  String? workOrderId,
  String? duplicateOf,
}) => DamageReport(
  id: id,
  reporterId: fakeRequestor.uid,
  reporterName: 'Maria Santos',
  title: title,
  description: 'The fan wobbles and sparks at the switch.',
  requestorPriority: PriorityLevel.high,
  requestorCategory: requestorCategory,
  status: status,
  facilityId: 'fac-science-lab1',
  facilityName: 'Science Building',
  locationDescription: location,
  rejectionReason: rejectionReason,
  category: category,
  officialPriority: officialPriority,
  reviewedBy: reviewedBy,
  workOrderId: workOrderId,
  duplicateOf: duplicateOf,
  submittedAt: submittedAt ?? DateTime.now().subtract(const Duration(hours: 3)),
  updatedAt: DateTime.now(),
);

/// An [AuthService] whose session changes as a real one would: signing in
/// emits the user, signing out emits null.
class ScriptedAuthService implements AuthService {
  ScriptedAuthService({AuthUser? signedIn}) : _user = signedIn;

  AuthUser? _user;
  final _changes = StreamController<AuthUser?>.broadcast();

  /// What the next sign-in answers. Defaults to the requestor.
  Result<AuthUser> signInResult = const Result.success(fakeRequestor);

  /// What [register] answers before writing the profile.
  Result<void> registerResult = const Result.success(null);

  final registered = <String>[];
  int signInCalls = 0;

  @override
  AuthUser? get currentUser => _user;

  @override
  Stream<AuthUser?> authStateChanges() async* {
    yield _user;
    yield* _changes.stream;
  }

  @override
  Future<Result<AuthUser>> signInWithEmailAndPassword({
    required String email,
    required String password,
    Set<UserRole>? onlyRoles,
  }) async {
    signInCalls++;
    final result = signInResult;
    // As the real service: another role is turned away, never signed in
    // (2026-12-20).
    if (result case Success(:final value)
        when onlyRoles != null && !onlyRoles.contains(value.role)) {
      return const Result.failure(WrongSignInPageFailure());
    }
    if (result case Success(:final value)) {
      _user = value;
      _changes.add(value);
    }
    return result;
  }

  @override
  Future<Result<void>> register({
    required String email,
    required String password,
    required Future<Result<void>> Function(String uid) writeProfile,
  }) async {
    registered.add(email);
    if (registerResult case Error()) return registerResult;
    // Signs nobody in, as the real one leaves things.
    return writeProfile('new-faculty-${registered.length}');
  }

  @override
  Future<Result<void>> signOut() async {
    _user = null;
    _changes.add(null);
    return const Result.success(null);
  }

  @override
  Future<Result<void>> sendPasswordResetEmail({required String email}) async =>
      const Result.success(null);

  @override
  Future<Result<void>> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async => const Result.success(null);

  Future<void> dispose() => _changes.close();
}

/// The requestor's reports, live: answers the home screen, My Reports and
/// the detail page, takes what the form files, and lets a test change a
/// report or its history as an administrator would — every open listener
/// hears of it, as Firestore's would.
class FakeRequestorReportRepository extends FakeSubmittingReportRepository {
  FakeRequestorReportRepository({List<DamageReport>? reports, this.failure})
    : _reports = {
        for (final report in reports ?? const <DamageReport>[])
          report.id: report,
      };

  final Map<String, DamageReport> _reports;
  final Map<String, List<StatusChange>> _histories = {};
  final _changes = StreamController<void>.broadcast();

  /// When set, listening to the requestor's reports fails with this.
  Failure? failure;

  /// When set, listening to a report's status history fails with this.
  Failure? historyFailure;

  final reporterQueries = <String>[];

  /// How many listeners are open on reports or histories right now — zero
  /// once every screen using them has gone.
  int get openListeners => _open;
  int _open = 0;

  /// Saves [report] over its earlier version, as an administrator's change
  /// would land.
  /// The report as it stands, if there is one.
  DamageReport? byId(String id) => _reports[id];

  void put(DamageReport report) {
    _reports[report.id] = report;
    _changes.add(null);
  }

  /// Appends to a report's status history.
  void record(String reportId, StatusChange change) {
    (_histories[reportId] ??= []).add(change);
    _changes.add(null);
  }

  final Map<String, ReportWorkDetails> _work = {};

  /// What `report_work_details` answers for a report (2026-12-22): its
  /// planned day, what the technician did.
  void putWork(String reportId, ReportWorkDetails details) {
    _work[reportId] = details;
    _changes.add(null);
  }

  @override
  Stream<Result<ReportWorkDetails>> watchWorkDetails(String reportId) =>
      _live(() => Result.success(_work[reportId] ?? ReportWorkDetails.none));

  /// What the requestor answered to "is it fixed?", for assertions.
  final confirmations = <({String reportId, bool fixed, String? reason})>[];

  /// As app.confirm_repair: the answer on the report and its timeline
  /// (2026-12-05).
  @override
  Future<Result<void>> confirmRepair({
    required String reportId,
    required bool fixed,
    required AuditActor actor,
    String? reason,
    String? photoUrl,
  }) async {
    final report = _reports[reportId];
    if (report == null) {
      return const Result.failure(NotFoundFailure('No such report.'));
    }
    final clean = reason?.trim();
    if (!fixed && (clean == null || clean.isEmpty)) {
      return const Result.failure(
        ValidationFailure('Say what is still wrong, so GSU can fix it.'),
      );
    }
    confirmations.add((reportId: reportId, fixed: fixed, reason: clean));
    final now = clock.now().toUtc();
    _reports[reportId] = report.copyWith(
      requestorConfirmation: fixed
          ? RepairConfirmation.fixed
          : RepairConfirmation.notFixed,
      confirmationNote: fixed ? null : clean,
      confirmationPhotoUrl: photoUrl,
      confirmedAt: now,
    );
    record(
      reportId,
      StatusChange(
        id: 'confirm-${confirmations.length}',
        status: ReportStatus.completed,
        event: fixed ? TimelineEvent.confirmed : TimelineEvent.notFixed,
        changedAt: now,
        changedBy: actor.id,
        note: fixed ? null : clean,
      ),
    );
    return const Result.success(null);
  }

  /// The current answer, then a fresh one after every change.
  Stream<T> _live<T>(T Function() read) => Stream.multi((listener) {
    _open++;
    listener.add(read());
    final changes = _changes.stream.listen((_) => listener.add(read()));
    listener.onCancel = () {
      _open--;
      return changes.cancel();
    };
  });

  @override
  Stream<Result<List<DamageReport>>> watchByReporter(String reporterId) {
    reporterQueries.add(reporterId);
    if (failure case final failure?) {
      return Stream.value(Result.failure(failure));
    }
    return _live(
      () => Result.success(
        _reports.values
            .where((report) => report.reporterId == reporterId)
            .toList()
          ..sort((a, b) => b.submittedAt.compareTo(a.submittedAt)),
      ),
    );
  }

  @override
  Stream<Result<DamageReport>> watchById(String id) => _live(
    () => switch (_reports[id]) {
      final report? => Result.success(report),
      null => const Result.failure(NotFoundFailure('No such report.')),
    },
  );

  @override
  Stream<Result<List<StatusChange>>> watchStatusHistory(String reportId) {
    if (historyFailure case final failure?) {
      return Stream.value(Result.failure(failure));
    }
    return _live(
      () => Result.success(
        (_histories[reportId] ?? const <StatusChange>[]).toList()
          ..sort((a, b) => a.changedAt.compareTo(b.changedAt)),
      ),
    );
  }

  Future<void> dispose() => _changes.close();

  @override
  Future<Result<void>> submit({
    required String reportId,
    required ReportSubmission submission,
  }) async {
    final result = await super.submit(
      reportId: reportId,
      submission: submission,
    );
    if (result.isSuccess) {
      final coordinates = submission.coordinates;
      put(
        DamageReport(
          id: reportId,
          reporterId: submission.reporter.id,
          reporterName: submission.reporter.name,
          title: submission.title,
          description: submission.description,
          requestorPriority: submission.requestorPriority,
          requestorCategory: submission.requestorCategory,
          status: ReportStatus.submitted,
          facilityId: submission.facilityId,
          facilityName: submission.facilityName,
          locationDescription: submission.locationDescription,
          coordinates: coordinates == null
              ? null
              : GeoCoordinates(
                  latitude: coordinates.latitude,
                  longitude: coordinates.longitude,
                ),
          photoUrls: submission.photoUrls,
          submittedAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );
    }
    return result;
  }
}

/// Users: the signed-in profile, and what sign-up writes.
class FakeRequestorUserRepository implements UserRepository {
  FakeRequestorUserRepository({AppUser? profile, this.writeResult})
    : profile = profile ?? fakeRequestorProfile();

  final AppUser profile;
  final Result<void>? writeResult;
  final created = <AppUser>[];

  /// Every push token written to the account, null for a cleared one.
  final tokens = <String?>[];

  /// Set, and a token write waits for it: a slow network (2026-12-20).
  Completer<void>? tokenGate;

  @override
  Future<Result<AppUser>> getById(String uid) async => uid == profile.id
      ? Result.success(profile)
      : const Result.failure(NotFoundFailure('No such account.'));

  @override
  Future<Result<void>> setFcmToken(String uid, String? token) async {
    if (tokenGate case final gate?) await gate.future;
    tokens.add(token);
    return const Result.success(null);
  }

  @override
  Future<Result<void>> createSelfRegistration(AppUser user) async {
    created.add(user);
    return writeResult ?? const Result.success(null);
  }

  final _accountChanges = StreamController<void>.broadcast();

  /// An administrator changed the account (2026-11-17): the signed-in
  /// person's own account is read again, as the live view would.
  void accountChanged() => _accountChanges.add(null);

  @override
  Stream<Result<AppUser>> watchById(String uid) async* {
    yield await getById(uid);
    yield* _accountChanges.stream.asyncMap((_) => getById(uid));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Backend reachability a test can switch, for the offline banner.
class FakeConnectivityService implements ConnectivityService {
  final _changes = StreamController<BackendReachability>.broadcast();
  BackendReachability _current = BackendReachability.online;

  void set(BackendReachability reachability) {
    _current = reachability;
    _changes.add(reachability);
  }

  @override
  BackendReachability get current => _current;

  @override
  Stream<BackendReachability> get reachability async* {
    yield _current;
    yield* _changes.stream;
  }

  @override
  Future<Result<bool>> checkReachable() async =>
      Result.success(_current == BackendReachability.online);

  Future<void> dispose() => _changes.close();
}

/// The fakes one test works with.
class RequestorHarness {
  RequestorHarness({
    AuthUser? signedIn = fakeRequestor,
    List<DamageReport>? reports,
    AppUser? profile,
    List<AppNotification> notices = const [],
    this.monitor,
  }) : auth = ScriptedAuthService(signedIn: signedIn),
       reports = FakeRequestorReportRepository(reports: reports),
       users = FakeRequestorUserRepository(profile: profile),
       notifications = FakeNotificationRepository(notices);

  final ScriptedAuthService auth;

  /// The session's clock, when a test needs to move it (2026-11-14); the
  /// app's own otherwise.
  final InactivityMonitor? monitor;

  /// What the app told the database about the session.
  final sessions = FakeSessionRepository();
  final FakeRequestorReportRepository reports;
  final FakeRequestorUserRepository users;
  final FakeNotificationRepository notifications;
  final push = FakeNotificationService();
  final location = FakeLocationService();

  /// Ratings (3.C). Rating a report closes it here, as the real transaction
  /// does.
  late final feedback = FakeFeedbackRepository(
    onRated: (reportId) {
      final report = reports.byId(reportId);
      if (report == null) return;
      reports.put(
        report.copyWith(status: ReportStatus.closed, updatedAt: DateTime.now()),
      );
    },
  );
  final picker = FakePhotoPicker();
  final camera = FakeCameraService();
  final storage = FakeStorageService();
  final facilities = FakeFacilityRepository();
  final connectivity = FakeConnectivityService();

  /// The keyword dictionary a new report is classified with (4.A).
  final config = FakeConfigRepository();

  /// The departments Create Account offers (2026-11-17).
  final departments = FakeDepartmentRepository(
    FakeDepartmentRepository.sample(),
  );

  /// Boots the app at [start] on a phone-sized screen.
  ///
  /// [settle] false leaves it at the first frame, for a loading state.
  ///
  /// [overrides] go on top of the harness's own.
  Future<void> pump(
    WidgetTester tester, {
    String start = RoutePaths.staffHome,
    bool settle = true,
    List<Override> overrides = const [],
  }) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(auth.dispose);
    addTearDown(reports.dispose);
    addTearDown(connectivity.dispose);
    addTearDown(notifications.dispose);
    addTearDown(push.dispose);
    addTearDown(feedback.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          // The real LiveSync, over a channel that needs no server (2026-11-25).
          changeChannelOpenerProvider.overrideWithValue(openFakeChangeChannel),
          signedInCheckProvider.overrideWithValue(() => true),
          appConfigProvider.overrideWithValue(testAppConfig()),
          startLocationProvider.overrideWithValue(start),
          authServiceProvider.overrideWithValue(auth),
          damageReportRepositoryProvider.overrideWithValue(reports),
          userRepositoryProvider.overrideWithValue(users),
          facilityRepositoryProvider.overrideWithValue(facilities),
          photoPickerServiceProvider.overrideWithValue(picker),
          cameraServiceProvider.overrideWithValue(camera),
          locationServiceProvider.overrideWithValue(location),
          storageServiceProvider.overrideWithValue(storage),
          connectivityServiceProvider.overrideWithValue(connectivity),
          notificationRepositoryProvider.overrideWithValue(notifications),
          notificationServiceProvider.overrideWithValue(push),
          feedbackRepositoryProvider.overrideWithValue(feedback),
          configRepositoryProvider.overrideWithValue(config),
          mapTileLayerProvider.overrideWithValue(const SizedBox.shrink()),
          qrScanLauncherProvider.overrideWithValue((_) async => null),
          mapPinLauncherProvider.overrideWithValue((_, _) async => null),
          sessionRepositoryProvider.overrideWithValue(sessions),
          departmentRepositoryProvider.overrideWithValue(departments),
          if (monitor case final monitor?)
            inactivityMonitorProvider.overrideWithValue(monitor),
          ...overrides,
        ],
        child: const GsuhubApp(),
      ),
    );
    if (settle) await tester.pumpAndSettle();
  }
}

/// Opens the Settings tab and logs out, as a person would: Logout is at
/// the foot of Settings (on the profile before 2026-12-08), and asks
/// before it ends the session.
Future<void> logOutFromSettings(
  WidgetTester tester, {
  bool confirm = true,
}) async {
  await tester.tap(
    find.descendant(
      of: find.byType(FloatingNavBar),
      matching: find.text('Settings'),
    ),
  );
  await tester.pumpAndSettle();
  final logout = find.widgetWithText(OutlinedButton, 'Logout');
  await tester.dragUntilVisible(
    logout,
    find.byType(ListView).first,
    const Offset(0, -250),
  );
  await tester.pumpAndSettle();
  await tester.tap(logout);
  await tester.pumpAndSettle();
  await tester.tap(
    confirm
        ? find.widgetWithText(FilledButton, 'Logout')
        : find.widgetWithText(TextButton, 'Cancel'),
  );
  await tester.pumpAndSettle();
}

/// Takes a photo on the report form's camera step and goes on to the
/// details (2026-12-08).
Future<void> reportPhotoThenNext(WidgetTester tester) async {
  await tester.tap(find.byKey(CameraStep.shutterKey));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(CameraStep.nextKey));
  await tester.pumpAndSettle();
}

/// Through the report form's photo and details steps to its location step
/// (2026-12-08): a photo, then [title], High, Carpentry and a description.
Future<void> reportToPlace(
  WidgetTester tester, {
  String title = 'Cracked window pane',
}) async {
  Future<void> tapVisible(Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  await reportPhotoThenNext(tester);
  await tester.enterText(
    find.widgetWithText(TextField, 'e.g., Broken Ceiling Fan'),
    title,
  );
  await tapVisible(find.text('Select Level'));
  await tester.tap(find.text('High').last);
  await tester.pumpAndSettle();
  await tapVisible(find.text('Select Type'));
  await tester.tap(find.text('Carpentry').last);
  await tester.pumpAndSettle();
  await tester.enterText(
    find.widgetWithText(
      TextField,
      "e.g., The ceiling fan won't turn on and smells like burning.",
    ),
    'The pane beside the door is cracked across.',
  );
  await tapVisible(find.widgetWithText(FilledButton, 'Next'));
}

/// Where the app currently is — the page on top, pushed pages included.
String currentPath(WidgetTester tester) {
  final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
  final router = app.routerConfig! as GoRouter;
  return router.state.uri.path;
}
