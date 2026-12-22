import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:gsuhub/app.dart';
import 'package:gsuhub/core/constants/damage_categories.dart';
import 'package:gsuhub/core/di/repository_providers.dart';
import 'package:gsuhub/core/di/service_providers.dart';
import 'package:gsuhub/core/enums/account_status.dart';
import 'package:gsuhub/core/enums/audit_action.dart';
import 'package:gsuhub/core/enums/personnel_availability.dart';
import 'package:gsuhub/core/enums/priority_level.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/core/enums/user_role.dart';
import 'package:gsuhub/core/enums/work_order_status.dart';
import 'package:gsuhub/core/errors/failures.dart';
import 'package:gsuhub/core/services/account_provisioning_service.dart';
import 'package:gsuhub/core/services/auth_service.dart';
import 'package:gsuhub/core/services/file_download_service.dart';
import 'package:gsuhub/core/services/sign_in_persistence.dart';
import 'package:gsuhub/core/session/inactivity_monitor.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/features/audit/data/models/audit_actor.dart';
import 'package:gsuhub/features/audit/data/models/audit_log_entry.dart';
import 'package:gsuhub/features/audit/data/models/audit_page.dart';
import 'package:gsuhub/features/audit/data/repositories/audit_log_repository.dart';
import 'package:gsuhub/features/damage_reports/data/models/damage_report.dart';
import 'package:gsuhub/features/damage_reports/data/models/report_assessment.dart';
import 'package:gsuhub/features/damage_reports/data/repositories/damage_report_repository.dart';
import 'package:gsuhub/features/feedback/data/models/service_feedback.dart';
import 'package:gsuhub/features/feedback/data/repositories/feedback_repository.dart';
import 'package:gsuhub/features/notifications/data/models/app_notification.dart';
import 'package:gsuhub/features/notifications/data/repositories/notification_repository.dart';
import 'package:gsuhub/features/settings/presentation/support_providers.dart';
import 'package:gsuhub/features/user_management/data/models/app_user.dart';
import 'package:gsuhub/features/user_management/data/repositories/user_repository.dart';
import 'package:gsuhub/features/work_orders/data/models/work_order.dart';
import 'package:gsuhub/features/work_orders/data/repositories/work_order_repository.dart';

import 'fake_admin_preferences.dart';
import 'fake_config_repository.dart';
import 'fake_departments.dart';
import 'fake_holidays.dart';
import 'fake_live_sync.dart';
import 'fake_requestor_app.dart' show FakeConnectivityService;
import 'fake_session.dart';
import 'test_app_config.dart';

/// Stand-ins for the auth service and the three repositories the admin
/// shell and dashboard read from.
///
/// The alternative — a `fake_cloud_firestore` instance behind the real
/// repositories — would exercise Firestore's query semantics, which 1.C
/// already covers. What is under test here is the widget layer, so the
/// backend is reduced to "here is a value, here is an empty list, here is
/// a failure" and nothing more.

const fakeAdminUser = AuthUser(
  uid: 'admin-1',
  email: 'admin@dorsu.edu.ph',
  role: UserRole.admin,
);

/// Wraps [child] in a scope that stands the admin UI up without Firebase.
///
/// Returns the scope rather than a list of overrides because Riverpod's
/// `Override` type is sealed and unexported, so a helper cannot name it.
///
/// The defaults describe the empty case: signed in, no reports, no
/// activity, no notifications. Pass arguments to describe a fuller — or a
/// broken — backend.
ProviderScope fakeAdminScope({
  required Widget child,
  AuthUser? user = fakeAdminUser,
  AuthService? authService,
  Result<List<DamageReport>> reports = const Result.success(<DamageReport>[]),
  Result<List<AuditLogEntry>> activity = const Result.success(
    <AuditLogEntry>[],
  ),
  Result<int> unreadCount = const Result.success(0),
  Result<List<WorkOrder>> workOrders = const Result.success(<WorkOrder>[]),
  Result<List<AppUser>> personnel = const Result.success(<AppUser>[]),
  FakeDamageReportRepository? reportRepository,
  FakeConfigRepository? config,
  FakeWorkOrderRepository? workOrderRepository,
  NotificationRepository? notificationRepository,
  FakeUserRepository? userRepository,
  FakeAccountProvisioningService? provisioning,
  FakeFileDownloadService? downloads,
  FakeSessionRepository? sessions,
  FakeDepartmentRepository? departments,
  FakeHolidayRepository? holidays,
  // The ratings Analytics reads for its period (2026-12-01).
  List<ServiceFeedback> feedback = const [],
  // A monitor with a clock the test controls, for the session's expiry.
  InactivityMonitor? monitor,
  bool useEmulator = false,
  String? startLocation,
  // The version the footer shows (2026-12-02); none by default, as in a
  // test the platform cannot be asked.
  String? appVersion,
  // The administrator's own preferences and saved filters (2026-12-02).
  FakeAdminPreferencesRepository? preferences,
  // Anything else a test needs in place.
  List<Override> extraOverrides = const [],
}) => ProviderScope(
  overrides: [
    adminPreferencesRepositoryProvider.overrideWithValue(
      preferences ?? FakeAdminPreferencesRepository(),
    ),
    if (appVersion != null)
      appVersionProvider.overrideWith((ref) async => appVersion),
    ...extraOverrides,
    // The real LiveSync, over a channel that needs no server (2026-11-25).
    changeChannelOpenerProvider.overrideWithValue(openFakeChangeChannel),
    signedInCheckProvider.overrideWithValue(() => true),
    signInPersistenceProvider.overrideWithValue(FakeSignInPersistence()),
    // Reachability, which LiveSync listens to: online, and no server.
    connectivityServiceProvider.overrideWithValue(FakeConnectivityService()),
    sessionRepositoryProvider.overrideWithValue(
      sessions ?? FakeSessionRepository(),
    ),
    departmentRepositoryProvider.overrideWithValue(
      departments ??
          FakeDepartmentRepository(FakeDepartmentRepository.sample()),
    ),
    // None by default: only Saturdays and Sundays are left out of the
    // date pickers (2026-11-26).
    feedbackRepositoryProvider.overrideWithValue(RatingsInRange(feedback)),
    holidayRepositoryProvider.overrideWithValue(
      holidays ?? FakeHolidayRepository(),
    ),
    if (monitor != null) inactivityMonitorProvider.overrideWithValue(monitor),
    appConfigProvider.overrideWithValue(
      testAppConfig(useEmulator: useEmulator),
    ),
    // Tests never run as web, so the app would otherwise open as the
    // mobile app. Null boots the administrator console, as the web build
    // does.
    startLocationProvider.overrideWithValue(startLocation),
    authServiceProvider.overrideWithValue(
      authService ?? FakeAuthService(user: user),
    ),
    damageReportRepositoryProvider.overrideWithValue(
      reportRepository ?? FakeDamageReportRepository(reports),
    ),
    configRepositoryProvider.overrideWithValue(
      config ?? FakeConfigRepository(),
    ),
    auditLogRepositoryProvider.overrideWithValue(
      FakeAuditLogRepository(activity),
    ),
    notificationRepositoryProvider.overrideWithValue(
      notificationRepository ?? FakeNotificationRepository(unreadCount),
    ),
    workOrderRepositoryProvider.overrideWithValue(
      workOrderRepository ?? FakeWorkOrderRepository(workOrders),
    ),
    userRepositoryProvider.overrideWithValue(
      userRepository ??
          FakeUserRepository(personnel: personnel, signedIn: user),
    ),
    accountProvisioningServiceProvider.overrideWithValue(
      provisioning ?? FakeAccountProvisioningService(),
    ),
    fileDownloadServiceProvider.overrideWithValue(
      downloads ?? FakeFileDownloadService(),
    ),
  ],
  child: child,
);

/// Each repository fake implements its interface through `noSuchMethod`,
/// so it carries only the members the UI actually calls. Hand-writing
/// stubs for all twenty-odd methods would be noise, and would need editing
/// every time an unrelated method joined a contract.

class FakeAuthService implements AuthService {
  FakeAuthService({this.user});

  final AuthUser? user;

  int signInCallCount = 0;
  int signOutCallCount = 0;

  @override
  AuthUser? get currentUser => user;

  @override
  Stream<AuthUser?> authStateChanges() => Stream.value(user);

  @override
  Future<Result<AuthUser>> signInWithEmailAndPassword({
    required String email,
    required String password,
    Set<UserRole>? onlyRoles,
  }) async {
    signInCallCount++;
    final signedIn = user;
    if (signedIn == null) {
      return const Result.failure(PermissionFailure('No user configured.'));
    }
    // As the real service: another role is turned away (2026-12-20).
    if (onlyRoles != null && !onlyRoles.contains(signedIn.role)) {
      return const Result.failure(WrongSignInPageFailure());
    }
    return Result.success(signedIn);
  }

  @override
  Future<Result<void>> sendPasswordResetEmail({required String email}) async =>
      const Result.success(null);

  /// What [changePassword] answers (2026-12-01).
  Result<void> changePasswordResult = const Result.success(null);

  /// The password changes asked for: (current, new).
  final passwordChanges = <(String, String)>[];

  @override
  Future<Result<void>> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    passwordChanges.add((currentPassword, newPassword));
    return changePasswordResult;
  }

  /// What [register] returns; a profile write that fails wins over it.
  Result<void> registerResult = const Result.success(null);

  /// The addresses [register] was asked to create.
  final registered = <String>[];

  @override
  Future<Result<void>> register({
    required String email,
    required String password,
    required Future<Result<void>> Function(String uid) writeProfile,
  }) async {
    registered.add(email);
    if (registerResult case Error()) return registerResult;
    return writeProfile('new-uid-${registered.length}');
  }

  @override
  Future<Result<void>> signOut() async {
    signOutCallCount++;
    return const Result.success(null);
  }
}

/// The reports, held in memory and live: an assessment, a merge or a
/// keep-separate decision changes them, and every watcher sees it, as with
/// Firestore. The decisions themselves are recorded for assertions; the
/// rules they obey are the real repository's, tested against it.
class FakeDamageReportRepository implements DamageReportRepository {
  FakeDamageReportRepository(Result<List<DamageReport>> reports)
    : _failure = switch (reports) {
        Error(:final failure) => failure,
        Success() => null,
      },
      _store = {
        if (reports case Success(:final value))
          for (final report in value) report.id: report,
      };

  final Failure? _failure;
  final Map<String, DamageReport> _store;
  final _changes = StreamController<void>.broadcast();

  Result<List<DamageReport>> get _reports => switch (_failure) {
    final failure? => Result.failure(failure),
    null => Result.success(List.unmodifiable(_store.values)),
  };

  /// The report as it now stands, or null.
  DamageReport? byId(String id) => _store[id];

  /// What the next decision answers instead of applying, when set.
  Failure? decisionFailure;

  /// What [countSimilarReports] answers.
  Result<int> similarCount = const Result.success(1);

  final assessments = <({String reportId, ReportAssessment assessment})>[];

  /// The version of the report each review said it was made from.
  final assessmentVersions = <DateTime?>[];

  /// Every review move asked for, refused or not.
  final transitions = <({String reportId, ReportStatus to, String? reason})>[];

  /// When set, a review move waits for it before answering: the time a
  /// real save spends on its way to the database and back.
  Completer<void>? saving;

  @override
  Future<Result<void>> transitionStatus({
    required String reportId,
    required ReportStatus to,
    required AuditActor actor,
    String? reason,
  }) async {
    transitions.add((reportId: reportId, to: to, reason: reason));
    await saving?.future;
    if (decisionFailure case final failure?) return Result.failure(failure);
    _put(
      _store[reportId]!.copyWith(
        status: to,
        rejectionReason: reason,
        updatedAt: DateTime.now(),
      ),
    );
    return const Result.success(null);
  }

  final merges = <({String parentReportId, List<String> duplicateReportIds})>[];
  final keptSeparate = <({String reportId, String otherReportId})>[];
  final similarQueries =
      <({String facilityId, DamageCategory category, DateTime since})>[];

  void _put(DamageReport report) {
    _store[report.id] = report;
    _changes.add(null);
  }

  /// [report] as another administrator saved it, arriving live.
  void changedElsewhere(DamageReport report) => _put(report);

  /// Reports archived through [setArchived], in order (2026-12-01).
  final archived = <String>[];

  /// Archives a finished report, as the database does; refuses one that
  /// is not closed, merged or rejected.
  @override
  Future<Result<void>> setArchived({
    required String reportId,
    required bool archived,
    required AuditActor actor,
  }) async {
    final report = _store[reportId];
    if (report == null) return const Result.failure(NotFoundFailure('gone'));
    if (archived &&
        !{
          ReportStatus.closed,
          ReportStatus.merged,
          ReportStatus.rejected,
          ReportStatus.archived,
        }.contains(report.status)) {
      return const Result.failure(ValidationFailure('not finished'));
    }
    if (archived) this.archived.add(reportId);
    _put(report.copyWith(archivedAt: DateTime.now().toUtc()));
    return const Result.success(null);
  }

  /// Whose reports the faculty and staff screens asked for.
  final reporterQueries = <String>[];

  /// Answers with every report given, whoever asks: keeping to one's own
  /// is the query's and the security rules' job, tested against them.
  @override
  Stream<Result<List<DamageReport>>> watchByReporter(String reporterId) {
    reporterQueries.add(reporterId);
    return Stream.value(_reports);
  }

  @override
  Future<Result<DamageReport>> getById(String id) async => switch (_reports) {
    Success(:final value) =>
      value.where((report) => report.id == id).isEmpty
          ? const Result.failure(
              NotFoundFailure('The requested record no longer exists.'),
            )
          : Result.success(value.firstWhere((report) => report.id == id)),
    Error(:final failure) => Result.failure(failure),
  };

  @override
  Stream<Result<DamageReport>> watchById(String id) async* {
    yield await getById(id);
    yield* _changes.stream.asyncMap((_) => getById(id));
  }

  @override
  Stream<Result<List<DamageReport>>> watchAll({
    ReportStatus? status,
    PriorityLevel? priority,
    String? categoryId,
    bool excludeDuplicates = true,
  }) async* {
    yield _reports;
    yield* _changes.stream.map((_) => _reports);
  }

  @override
  Future<Result<void>> recordAssessment({
    required String reportId,
    required ReportAssessment assessment,
    required AuditActor actor,
    DateTime? basedOnUpdate,
  }) async {
    assessmentVersions.add(basedOnUpdate);
    if (decisionFailure case final failure?) return Result.failure(failure);
    assessments.add((reportId: reportId, assessment: assessment));
    _put(
      _store[reportId]!.copyWith(
        category: assessment.category,
        classifiedAutomatically: assessment.classifiedAutomatically,
        severityRating: assessment.severityRating,
        safetyRiskRating: assessment.safetyRiskRating,
        frequencyRating: assessment.frequencyRating,
        locationImportanceRating: assessment.locationImportanceRating,
        priorityScore: assessment.priorityScore,
        recommendedPriority: assessment.recommendedPriority,
        officialPriority: assessment.officialPriority,
        reviewedBy: actor.id,
        reviewedAt: DateTime.now(),
      ),
    );
    return const Result.success(null);
  }

  /// Every rescheduling asked for.
  final reschedules =
      <({String reportId, String reason, DateTime rescheduledTo})>[];

  @override
  Future<Result<void>> reschedule({
    required String reportId,
    required String reason,
    required DateTime rescheduledTo,
    required AuditActor actor,
  }) async {
    reschedules.add((
      reportId: reportId,
      reason: reason,
      rescheduledTo: rescheduledTo,
    ));
    if (decisionFailure case final failure?) return Result.failure(failure);
    _put(
      _store[reportId]!.copyWith(
        rescheduledTo: rescheduledTo,
        rescheduleReason: reason.trim(),
        updatedAt: DateTime.now(),
      ),
    );
    return const Result.success(null);
  }

  @override
  Future<Result<int>> countSimilarReports({
    required String facilityId,
    required DamageCategory category,
    required DateTime since,
  }) async {
    similarQueries.add((
      facilityId: facilityId,
      category: category,
      since: since,
    ));
    return similarCount;
  }

  @override
  Future<Result<void>> mergeDuplicates({
    required String parentReportId,
    required List<String> duplicateReportIds,
    required AuditActor actor,
  }) async {
    if (decisionFailure case final failure?) return Result.failure(failure);
    merges.add((
      parentReportId: parentReportId,
      duplicateReportIds: duplicateReportIds,
    ));
    for (final id in duplicateReportIds) {
      _put(
        _store[id]!.copyWith(
          duplicateOf: parentReportId,
          status: ReportStatus.merged,
        ),
      );
    }
    return const Result.success(null);
  }

  @override
  Future<Result<void>> keepSeparate({
    required String reportId,
    required String otherReportId,
    required AuditActor actor,
  }) async {
    if (decisionFailure case final failure?) return Result.failure(failure);
    keptSeparate.add((reportId: reportId, otherReportId: otherReportId));
    for (final (id, other) in [
      (reportId, otherReportId),
      (otherReportId, reportId),
    ]) {
      final report = _store[id]!;
      _put(
        report.copyWith(
          dismissedDuplicateIds: [...report.dismissedDuplicateIds, other],
        ),
      );
    }
    return const Result.success(null);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeAuditLogRepository implements AuditLogRepository {
  FakeAuditLogRepository(this._entries);

  final Result<List<AuditLogEntry>> _entries;

  @override
  Future<Result<List<AuditLogEntry>>> query({
    AuditAction? action,
    String? entityType,
    DateTime? from,
    DateTime? to,
    int limit = 100,
  }) async => _entries;

  /// Paged as the database pages it.
  @override
  Stream<Result<AuditPage>> watchPage(AuditPageQuery query) =>
      Stream.value(_entries.map(query.pageOf));

  @override
  Stream<Result<List<AuditLogEntry>>> watchRecent({int limit = 100}) =>
      Stream.value(_entries.map((entries) => entries.take(limit).toList()));

  /// The same entries, whichever record is asked about.
  @override
  Future<Result<List<AuditLogEntry>>> getForEntity({
    required String entityType,
    required String entityId,
    int limit = 50,
  }) async => _entries;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeNotificationRepository implements NotificationRepository {
  FakeNotificationRepository(this._unread);

  final Result<int> _unread;

  @override
  Stream<Result<int>> watchUnreadCount(String userId) => Stream.value(_unread);

  /// The unread notices behind the navigation's badges (2026-11-26).
  List<AppNotification> unreadNotices = const [];

  /// Every batch the console read as a section opened.
  final markedManyRead = <List<String>>[];

  @override
  Stream<Result<List<AppNotification>>> watchForUser(
    String userId, {
    bool unreadOnly = false,
    int limit = 100,
  }) => Stream.value(Result.success(unreadNotices));

  @override
  Future<Result<void>> markManyAsRead(List<String> notificationIds) async {
    markedManyRead.add(notificationIds);
    return const Result.success(null);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeWorkOrderRepository implements WorkOrderRepository {
  FakeWorkOrderRepository(
    this._workOrders, {
    this.assignResult = const Result.success('wo-new'),
    this.statusResult = const Result.success(null),
  });

  final Result<List<WorkOrder>> _workOrders;

  /// What an assignment or a Kanban move returns. Set a failure to check
  /// that the screen surfaces the message rather than pretending it worked.
  final Result<String> assignResult;
  final Result<void> statusResult;

  final List<({String reportId, String personnelId, DateTime? scheduledFor})>
  assignments = [];
  final List<({String workOrderId, WorkOrderStatus status})> moves = [];

  @override
  Stream<Result<List<WorkOrder>>> watchAll({
    WorkOrderStatus? status,
    String? categoryId,
  }) => Stream.value(_workOrders);

  @override
  Future<Result<String>> assignFromReport({
    required String reportId,
    required String personnelId,
    required AuditActor actor,
    DateTime? scheduledFor,
  }) async {
    assignments.add((
      reportId: reportId,
      personnelId: personnelId,
      scheduledFor: scheduledFor,
    ));
    return assignResult;
  }

  @override
  Future<Result<void>> setStatus(
    String workOrderId,
    WorkOrderStatus status, {
    required AuditActor actor,
  }) async {
    moves.add((workOrderId: workOrderId, status: status));
    return statusResult;
  }

  /// Holds and resumes from the board (2026-12-10); they answer as a move.
  final List<({String workOrderId, String reason})> holds = [];
  final List<String> resumes = [];

  @override
  Future<Result<void>> hold({
    required String workOrderId,
    required String reason,
    required AuditActor actor,
  }) async {
    holds.add((workOrderId: workOrderId, reason: reason));
    return statusResult;
  }

  @override
  Future<Result<void>> resume({
    required String workOrderId,
    required AuditActor actor,
  }) async {
    resumes.add(workOrderId);
    return statusResult;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeUserRepository implements UserRepository {
  FakeUserRepository({
    required this.personnel,
    this.signedIn,
    Result<List<AppUser>>? accounts,
    this.writeResult = const Result.success(null),
  }) : accounts = accounts ?? personnel;

  final Result<List<AppUser>> personnel;
  final AuthUser? signedIn;

  /// Every account, for User Accounts. Defaults to [personnel].
  final Result<List<AppUser>> accounts;

  /// What the account writes answer.
  final Result<void> writeResult;

  final created = <AppUser>[];
  final updated = <AppUser>[];
  final statusChanges = <({String uid, AccountStatus status})>[];

  @override
  Stream<Result<List<AppUser>>> watchAll() => Stream.value(accounts);

  @override
  Future<Result<void>> createAccount({
    required AppUser user,
    required AuditActor actor,
  }) async {
    created.add(user);
    return writeResult;
  }

  @override
  Future<Result<void>> createSelfRegistration(AppUser user) async {
    created.add(user);
    return writeResult;
  }

  @override
  Future<Result<void>> updateAccount({
    required AppUser updated,
    required AuditActor actor,
  }) async {
    this.updated.add(updated);
    return writeResult;
  }

  @override
  Future<Result<void>> setAccountStatus(
    String uid,
    AccountStatus status, {
    required AuditActor actor,
  }) async {
    statusChanges.add((uid: uid, status: status));
    return writeResult;
  }

  @override
  Stream<Result<List<AppUser>>> watchPersonnel() => Stream.value(personnel);

  final _accountChanges = StreamController<void>.broadcast();

  /// An administrator changed the account (2026-11-17): the signed-in
  /// person's own account is read again, as the live view would.
  void accountChanged() => _accountChanges.add(null);

  @override
  Stream<Result<AppUser>> watchById(String uid) async* {
    yield await getById(uid);
    yield* _accountChanges.stream.asyncMap((_) => getById(uid));
  }

  /// Backs `currentActorProvider`, which names the actor on every audit
  /// entry.
  @override
  Future<Result<AppUser>> getById(String uid) async => Result.success(
    AppUser(
      id: uid,
      fullName: 'Ramon Dela Cruz',
      email: signedIn?.email ?? 'admin@dorsu.edu.ph',
      role: UserRole.admin,
      accountStatus: AccountStatus.active,
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    ),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A maintenance-personnel account for the assignment panel.
AppUser fakePersonnel({
  required String id,
  required String fullName,
  DamageCategory? specialization = DamageCategory.electrical,
  AccountStatus accountStatus = AccountStatus.active,
  int activeTaskCount = 0,
  PersonnelAvailability? availability,
}) => AppUser(
  id: id,
  fullName: fullName,
  email: '$id@dorsu.edu.ph',
  role: UserRole.maintenancePersonnel,
  availability: availability,
  accountStatus: accountStatus,
  specialization: specialization,
  activeTaskCount: activeTaskCount,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

/// Provisions without Firebase: hands back a uid and runs the profile
/// write, as the real service does, unless told to refuse first.
class FakeAccountProvisioningService implements AccountProvisioningService {
  FakeAccountProvisioningService({this.refusal, this.setupEmailSent = true});

  /// When set, provisioning fails with this before any profile is written
  /// — as an email already in use does.
  final Failure? refusal;
  final bool setupEmailSent;

  final emails = <String>[];

  @override
  Future<Result<ProvisionedAccount>> provision({
    required String email,
    required Future<Result<void>> Function(String uid) writeProfile,
  }) async {
    emails.add(email);
    if (refusal case final failure?) return Result.failure(failure);
    const uid = 'new-uid';
    return (await writeProfile(
      uid,
    )).map((_) => ProvisionedAccount(uid: uid, setupEmailSent: setupEmailSent));
  }
}

class FakeFileDownloadService implements FileDownloadService {
  final saved = <({String fileName, String contents})>[];

  @override
  Future<Result<void>> saveText({
    required String fileName,
    required String contents,
    String mimeType = 'text/csv',
  }) async {
    saved.add((fileName: fileName, contents: contents));
    return const Result.success(null);
  }

  /// Files offered as bytes: the QR label sheets (Objective 6.C).
  final savedBytes = <({String fileName, Uint8List bytes, String mimeType})>[];

  @override
  Future<Result<void>> saveBytes({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
  }) async {
    savedBytes.add((fileName: fileName, bytes: bytes, mimeType: mimeType));
    return const Result.success(null);
  }

  /// Files shown in a new tab: the dashboard's work order report.
  final opened = <({String fileName, Uint8List bytes, String mimeType})>[];

  @override
  Future<Result<bool>> openBytes({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
  }) async {
    opened.add((fileName: fileName, bytes: bytes, mimeType: mimeType));
    return const Result.success(true);
  }
}

/// Ratings for Analytics (2026-12-01): every one given, whatever range is
/// asked for.
class RatingsInRange implements FeedbackRepository {
  RatingsInRange(this.ratings);

  final List<ServiceFeedback> ratings;

  @override
  Future<Result<List<ServiceFeedback>>> getInRange({
    required DateTime from,
    required DateTime to,
  }) async => Result.success(ratings);

  /// The report page's rating card (2026-12-22).
  @override
  Stream<Result<ServiceFeedback?>> watchForReport(String reportId) =>
      Stream.value(
        Result.success(
          ratings.where((rating) => rating.reportId == reportId).firstOrNull,
        ),
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Records what the sign-in page asked for, instead of asking a browser.
class FakeSignInPersistence implements SignInPersistence {
  /// Each call's `remember`, in order.
  final List<bool> calls = [];

  @override
  Future<void> keepSignedIn({required bool remember}) async =>
      calls.add(remember);
}
