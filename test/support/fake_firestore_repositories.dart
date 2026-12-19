import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:gsuhub/core/constants/damage_categories.dart';
import 'package:gsuhub/core/constants/table_names.dart';
import 'package:gsuhub/core/data/geo_coordinates.dart';
import 'package:gsuhub/core/enums/account_status.dart';
import 'package:gsuhub/core/enums/item_condition.dart';
import 'package:gsuhub/core/enums/priority_level.dart';
import 'package:gsuhub/core/enums/repair_confirmation.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/core/enums/task_status.dart';
import 'package:gsuhub/core/enums/tool_status.dart';
import 'package:gsuhub/core/enums/user_role.dart';
import 'package:gsuhub/core/enums/work_order_status.dart';
import 'package:gsuhub/core/services/firebase/firebase_call_guard.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/features/audit/data/models/audit_actor.dart';
import 'package:gsuhub/features/damage_reports/data/models/damage_report.dart';
import 'package:gsuhub/features/facilities/data/models/facility.dart';
import 'package:gsuhub/features/inventory/data/models/inventory_item.dart';
import 'package:gsuhub/features/tasks/data/models/maintenance_task.dart';
import 'package:gsuhub/features/tools/data/models/tool.dart';
import 'package:gsuhub/features/tools/data/models/tool_loan.dart';
import 'package:gsuhub/features/user_management/data/models/app_user.dart';
import 'package:gsuhub/features/work_orders/data/models/work_order.dart';

import 'firestore_backend/core/data/firestore_records.dart';
import 'firestore_backend/core/services/firebase/firestore_service_impl.dart';
import 'firestore_backend/features/accomplishment/data/repositories/accomplishment_report_repository_firestore.dart';
import 'firestore_backend/features/accomplishment/data/repositories/material_usage_repository_firestore.dart';
import 'firestore_backend/features/damage_reports/data/repositories/damage_report_repository_firestore.dart';
import 'firestore_backend/features/facilities/data/repositories/facility_repository_firestore.dart';
import 'firestore_backend/features/feedback/data/repositories/feedback_repository_firestore.dart';
import 'firestore_backend/features/inventory/data/repositories/inventory_repository_firestore.dart';
import 'firestore_backend/features/inventory/data/repositories/material_allocation_repository_firestore.dart';
import 'firestore_backend/features/inventory/data/repositories/material_request_repository_firestore.dart';
import 'firestore_backend/features/tasks/data/repositories/task_repository_firestore.dart';
import 'firestore_backend/features/tools/data/repositories/tool_repository_firestore.dart';
import 'firestore_backend/features/user_management/data/repositories/user_repository_firestore.dart';
import 'firestore_backend/features/work_orders/data/repositories/work_order_repository_firestore.dart';
import 'test_app_config.dart';

/// The real repositories over an in-memory Firestore.
///
/// Used where the logic under test *is* the Firestore interaction — the
/// transactions that guard lifecycle moves — so a hand-written fake would
/// be testing itself. `fake_cloud_firestore` runs real transactions,
/// increments and server timestamps.
class FirestoreHarness {
  FirestoreHarness() : firestore = FakeFirebaseFirestore() {
    final guard = FirebaseCallGuard(testAppConfig());
    final db = FirestoreServiceImpl(firestore: firestore, guard: guard);
    reports = FirestoreDamageReportRepository(db: db, guard: guard);
    workOrders = FirestoreWorkOrderRepository(db: db, guard: guard);
    users = FirestoreUserRepository(db: db, guard: guard);
    feedback = FirestoreFeedbackRepository(db: db, guard: guard);
    tasks = FirestoreTaskRepository(db: db, guard: guard);
    accomplishments = FirestoreAccomplishmentReportRepository(
      db: db,
      guard: guard,
    );
    materials = FirestoreMaterialUsageRepository(db: db, guard: guard);
    tools = FirestoreToolRepository(db: db, guard: guard);
    inventory = FirestoreInventoryRepository(db: db, guard: guard);
    requests = FirestoreMaterialRequestRepository(db: db, guard: guard);
    allocations = FirestoreMaterialAllocationRepository(db: db, guard: guard);
    facilities = FirestoreFacilityRepository(db: db, guard: guard);
  }

  final FakeFirebaseFirestore firestore;
  late final FirestoreDamageReportRepository reports;
  late final FirestoreWorkOrderRepository workOrders;
  late final FirestoreUserRepository users;
  late final FirestoreFeedbackRepository feedback;
  late final FirestoreTaskRepository tasks;
  late final FirestoreAccomplishmentReportRepository accomplishments;
  late final FirestoreMaterialUsageRepository materials;
  late final FirestoreToolRepository tools;
  late final FirestoreInventoryRepository inventory;
  late final FirestoreMaterialRequestRepository requests;
  late final FirestoreMaterialAllocationRepository allocations;
  late final FirestoreFacilityRepository facilities;

  static const admin = AuditActor(id: 'admin-1', name: 'Ramon Dela Cruz');

  /// The technician [addWorkOrder] assigns by default (Objective 5).
  static const technician = AuditActor(
    id: 'personnel-1',
    name: 'Marcus Wright',
  );

  /// A material in stock (Objective 5.C).
  Future<void> addInventoryItem(
    String id, {
    String name = 'LED Bulbs',
    double quantity = 10,
    String unit = 'units',
    double minimum = 2,
    double? unitCost,
  }) => firestore
      .collection(TableNames.inventoryItems)
      .doc(id)
      .set(
        InventoryItem(
          id: id,
          name: name,
          category: 'Electrical',
          quantityAvailable: quantity,
          unitOfMeasurement: unit,
          storageLocation: 'GSU Store',
          qrCode: 'INV-${id.toUpperCase()}',
          minimumThreshold: minimum,
          unitCost: unitCost,
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ).toFields().forFirestore,
      );

  /// A room in service, with its printed QR code `FAC-<ID>` (2026-12-18).
  Future<void> addRoom(
    String id, {
    String building = 'Engineering Building',
    String room = 'Room 101',
  }) => firestore
      .collection(TableNames.facilities)
      .doc(id)
      .set(
        Facility(
          id: id,
          name: building,
          buildingName: building,
          roomIdentifier: room,
          locationDescription: '$building, $room',
          qrCode: 'FAC-${id.toUpperCase()}',
          isActive: true,
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ).toFields().forFirestore,
      );

  /// [toolId] lent the way the apps lend a tool since 2026-12-13: the
  /// technician scans it, and GSU confirms handing it over. The loan.
  Future<ToolLoan> lendTool(
    String toolId, {
    AuditActor borrower = technician,
    String? workOrderId,
  }) async {
    final tool = (await tools.getToolById(toolId))
        .fold((tool) => tool, (f) => throw StateError(f.message));
    final scanned = await tools.borrowTool(
      toolId: toolId,
      scannedCode: tool.qrCode,
      borrower: borrower,
      workOrderId: workOrderId,
    );
    if (scanned case Error(:final failure)) throw StateError(failure.message);
    final request =
        (await firestore
                .collection(TableNames.toolRequests)
                .where('toolId', isEqualTo: toolId)
                .where('status', isEqualTo: 'scanned')
                .get())
            .docs
            .single;
    final confirmed = await tools.confirmHandover(
      requestId: request.id,
      actor: admin,
    );
    if (confirmed case Error(:final failure)) {
      throw StateError(failure.message);
    }
    final loans = (await tools.getOpenLoansForPersonnel(borrower.id))
        .fold((loans) => loans, (f) => throw StateError(f.message));
    return loans.firstWhere((loan) => loan.toolId == toolId);
  }

  /// GSU confirms every hand-over a technician has scanned (2026-12-13).
  /// How many it confirmed.
  Future<int> confirmScanned() async {
    final scanned = await firestore
        .collection(TableNames.toolRequests)
        .where('status', isEqualTo: 'scanned')
        .get();
    for (final request in scanned.docs) {
      final confirmed = await tools.confirmHandover(
        requestId: request.id,
        actor: admin,
      );
      if (confirmed case Error(:final failure)) {
        throw StateError(failure.message);
      }
    }
    return scanned.docs.length;
  }

  /// A tool on the shelf, or out (Objective 5.C).
  /// A tool on the shelf; its label reads `TOOL-<toolCode>`.
  Future<void> addTool(
    String id, {
    ToolStatus status = ToolStatus.available,
    ItemCondition condition = ItemCondition.good,
    String toolCode = 'TL-0001',
    String name = 'Fluke Multimeter',
  }) => firestore
      .collection(TableNames.tools)
      .doc(id)
      .set(
        Tool(
          id: id,
          toolCode: toolCode,
          name: name,
          status: status,
          condition: condition,
          qrCode: 'TOOL-$toolCode',
          currentHolderId: status == ToolStatus.borrowed ? 'personnel-2' : null,
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ).toFields().forFirestore,
      );

  /// A task on a work order (Objective 5.A).
  Future<void> addTask(
    String id, {
    required String workOrderId,
    TaskStatus status = TaskStatus.pending,
    String assignedTo = 'personnel-1',
    DateTime? dueDate,
  }) => firestore
      .collection(TableNames.tasks)
      .doc(id)
      .set(
        MaintenanceTask(
          id: id,
          workOrderId: workOrderId,
          title: 'Replace the ballast',
          assignedTo: assignedTo,
          status: status,
          dueDate: dueDate,
          completedAt: status == TaskStatus.completed
              ? DateTime.utc(2026, 9, 2)
              : null,
          createdAt: DateTime.utc(2026, 9),
          updatedAt: DateTime.utc(2026, 9),
        ).toFields().forFirestore,
      );

  Future<void> addReport(
    String id, {
    ReportStatus status = ReportStatus.approved,
    DamageCategory? category = DamageCategory.electrical,
    PriorityLevel? officialPriority = PriorityLevel.high,
    String? workOrderId,
    String reporterId = 'faculty-1',
    DateTime? submittedAt,
    String title = 'Flickering lights',
    String? locationDescription,
    GeoCoordinates? coordinates,
    RepairConfirmation? confirmation,
    String? confirmationNote,
  }) => firestore
      .collection(TableNames.damageReports)
      .doc(id)
      .set(
        DamageReport(
          id: id,
          reporterId: reporterId,
          reporterName: 'Maria Santos',
          title: title,
          description: 'Lights in Room 101 flicker constantly.',
          requestorPriority: PriorityLevel.high,
          status: status,
          category: category,
          officialPriority: officialPriority,
          facilityId: 'fac-engineering',
          facilityName: 'Engineering Building',
          locationDescription: locationDescription,
          coordinates: coordinates,
          workOrderId: workOrderId,
          requestorConfirmation: confirmation,
          confirmationNote: confirmationNote,
          confirmedAt: confirmation == null ? null : DateTime.utc(2026, 9, 2),
          submittedAt: submittedAt ?? DateTime.utc(2026, 9),
          updatedAt: DateTime.utc(2026, 9),
        ).toFields().forFirestore,
      );

  Future<void> addPersonnel(
    String id, {
    AccountStatus accountStatus = AccountStatus.active,
    UserRole role = UserRole.maintenancePersonnel,
    int activeTaskCount = 0,
    String fullName = 'Marcus Wright',
  }) => firestore
      .collection(TableNames.users)
      .doc(id)
      .set(
        AppUser(
          id: id,
          fullName: fullName,
          email: '$id@dorsu.edu.ph',
          role: role,
          accountStatus: accountStatus,
          specialization: DamageCategory.electrical,
          activeTaskCount: activeTaskCount,
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ).toFields().forFirestore,
      );

  Future<void> addWorkOrder(
    String id, {
    required List<String> reportIds,
    required WorkOrderStatus status,
    List<String> assignedPersonnelIds = const ['personnel-1'],
    String? diagnosis,
    String title = 'Flickering lights',
    String? facilityId,
  }) => firestore
      .collection(TableNames.workOrders)
      .doc(id)
      .set(
        WorkOrder(
          id: id,
          reportIds: reportIds,
          title: title,
          description: 'Lights in Room 101 flicker constantly.',
          category: DamageCategory.electrical,
          priority: PriorityLevel.high,
          status: status,
          facilityId: facilityId,
          assignedPersonnelIds: assignedPersonnelIds,
          diagnosis: diagnosis,
          diagnosedAt: diagnosis == null ? null : DateTime.utc(2026, 9),
          diagnosedBy: diagnosis == null ? null : assignedPersonnelIds.first,
          createdBy: 'admin-1',
          createdAt: DateTime.utc(2026, 9),
          updatedAt: DateTime.utc(2026, 9),
        ).toFields().forFirestore,
      );

  Future<Map<String, dynamic>> doc(String collection, String id) async =>
      (await firestore.collection(collection).doc(id).get()).data() ?? {};

  Future<List<Map<String, dynamic>>> auditEntries() async =>
      (await firestore.collection(TableNames.auditLogs).get()).docs
          .map((doc) => doc.data())
          .toList();

  /// Every notification written, in no particular order.
  Future<List<Map<String, dynamic>>> notifications() async =>
      (await firestore.collection(TableNames.notifications).get()).docs
          .map((doc) => doc.data())
          .toList();

  /// A report's status history entries, in no particular order.
  Future<List<Map<String, dynamic>>> history(String reportId) async =>
      (await firestore
              .collection(TableNames.damageReports)
              .doc(reportId)
              .collection(TableNames.statusHistory)
              .get())
          .docs
          .map((doc) => doc.data())
          .toList();

  Future<int> count(String collection) async =>
      (await firestore.collection(collection).get()).size;
}

/// `Timestamp` values read back from the fake, for assertions that a
/// server timestamp was written without depending on the clock.
bool isTimestamp(Object? value) => value is Timestamp;
