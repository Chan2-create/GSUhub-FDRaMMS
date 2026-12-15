import '../../../../core/data/data_record.dart';
import '../../../../core/enums/item_condition.dart';
import '../../../../core/utils/record_converters.dart';

/// What an administrator asked of a technician about a tool (2026-11-16).
enum ToolRequestKind {
  /// Collect a tool from GSU: Check Out.
  checkOut,

  /// Hand a tool back to GSU: Check In.
  checkIn;

  /// The value persisted on `tool_requests.kind`.
  String get id => name;

  /// How the console and the app name the transaction.
  String get label => switch (this) {
    ToolRequestKind.checkOut => 'Check-Out',
    ToolRequestKind.checkIn => 'Check-In',
  };

  static ToolRequestKind fromId(String id) => ToolRequestKind.values.firstWhere(
    (kind) => kind.id == id,
    orElse: () =>
        throw ArgumentError.value(id, 'id', 'Unknown ToolRequestKind'),
  );
}

/// How a request stands in the database.
enum ToolRequestStatus {
  /// Waiting for the technician to scan the tool and confirm.
  pending,

  /// The technician scanned the tool; waiting for GSU to confirm or
  /// decline it (2026-12-13, the administrator's feedback).
  scanned,

  /// GSU confirmed the hand-over the technician scanned.
  confirmed,

  /// Withdrawn by an administrator, or declined once scanned.
  cancelled,

  /// A checkout not collected in time; the tool went back on the shelf.
  expired;

  /// The value persisted on `tool_requests.status`.
  String get id => name;

  static ToolRequestStatus fromId(String id) =>
      ToolRequestStatus.values.firstWhere(
        (status) => status.id == id,
        orElse: () =>
            throw ArgumentError.value(id, 'id', 'Unknown ToolRequestStatus'),
      );
}

/// A transaction's status as people read it, the table Chris's brief of
/// 2026-11-16 sets out: three for a checkout, three for a return, and the
/// two endings either can have.
enum ToolTransactionStatus {
  /// Check-Out: asked; the technician has not confirmed receipt.
  pendingConfirmation('Pending Confirmation'),

  /// Check-Out: the technician scanned the tool and confirmed receipt.
  borrowed('Borrowed'),

  /// Check-In: asked back; the technician has not confirmed the return.
  awaitingReturn('Awaiting Return'),

  /// Check-In: the requested time passed without the return confirmed.
  overdue('Overdue'),

  /// Check-In: the technician scanned the tool and confirmed the return.
  returned('Returned'),

  /// Either: the technician scanned the tool; GSU has yet to confirm it
  /// has handed it over or has it back (2026-12-13).
  awaitingGsu('Awaiting GSU'),

  /// Check-Out: the technician asked for it and GSU said no, with a
  /// reason (2026-12-16).
  declined('Declined'),

  /// Either: withdrawn by an administrator.
  cancelled('Cancelled'),

  /// Check-Out: not collected in time; the tool went back on the shelf.
  expired('Expired');

  const ToolTransactionStatus(this.label);

  final String label;

  /// Whether the technician, or GSU, still has something to do.
  bool get isOpen => switch (this) {
    pendingConfirmation || awaitingReturn || overdue || awaitingGsu => true,
    _ => false,
  };
}

/// A `tool_requests` row: one Check-Out or Check-In, kept for good as
/// the history of the tool's transactions.
///
/// Nothing about the tool changes when it is asked: a checkout reserves
/// the tool, and it becomes the technician's (a [ToolLoan]) only when they
/// scan it and GSU confirms handing it over; a return closes the loan only
/// when they scan it back and GSU confirms it has it (2026-12-13). A
/// technician who takes a tool off the shelf, or hands one back unasked,
/// makes a request of their own, already scanned: [isOwn]. The tool's
/// name, ID and code are kept as they were when asked, so the history
/// reads the same after the tool is renamed or deleted.
class ToolRequest {
  ToolRequest({
    required this.id,
    required this.kind,
    required this.toolId,
    required this.toolName,
    required this.toolCode,
    required this.qrCode,
    required this.personnelId,
    required this.requestedBy,
    required this.requestedAt,
    required this.status,
    this.checkoutAt,
    this.dueAt,
    this.expiresAt,
    this.purpose,
    this.message,
    this.workOrderId,
    this.loanId,
    this.confirmedAt,
    this.closedAt,
    this.closedBy,
    this.closeReason,
    this.scannedAt,
    this.returnCondition,
    this.returnNotes,
    this.confirmedBy,
  }) {
    RecordConverters.validateNotBlank(toolId, 'toolId');
    RecordConverters.validateNotBlank(personnelId, 'personnelId');
    // GSU's request names when; a return the technician makes unasked
    // has no time it was due.
    if (kind == ToolRequestKind.checkIn &&
        (loanId == null || (dueAt == null && requestedBy != personnelId))) {
      throw ArgumentError.value(
        loanId,
        'loanId',
        'A return request names the loan to close and when',
      );
    }
  }

  factory ToolRequest.fromRecord(DataRecord record) {
    final data = record.fields;
    return ToolRequest(
      id: record.id,
      kind: RecordConverters.requireEnum(data, 'kind', ToolRequestKind.fromId),
      toolId: RecordConverters.require<String>(data, 'toolId'),
      toolName: RecordConverters.require<String>(data, 'toolName'),
      toolCode: RecordConverters.require<String>(data, 'toolCode'),
      qrCode: RecordConverters.require<String>(data, 'qrCode'),
      personnelId: RecordConverters.require<String>(data, 'personnelId'),
      requestedBy: RecordConverters.require<String>(data, 'requestedBy'),
      requestedAt: RecordConverters.requireDate(data, 'requestedAt'),
      status: RecordConverters.requireEnum(
        data,
        'status',
        ToolRequestStatus.fromId,
      ),
      checkoutAt: RecordConverters.optionalDate(data, 'checkoutAt'),
      dueAt: RecordConverters.optionalDate(data, 'dueAt'),
      expiresAt: RecordConverters.optionalDate(data, 'expiresAt'),
      purpose: RecordConverters.optional<String>(data, 'purpose'),
      message: RecordConverters.optional<String>(data, 'message'),
      workOrderId: RecordConverters.optional<String>(data, 'workOrderId'),
      loanId: RecordConverters.optional<String>(data, 'loanId'),
      confirmedAt: RecordConverters.optionalDate(data, 'confirmedAt'),
      closedAt: RecordConverters.optionalDate(data, 'closedAt'),
      closedBy: RecordConverters.optional<String>(data, 'closedBy'),
      closeReason: RecordConverters.optional<String>(data, 'closeReason'),
      scannedAt: RecordConverters.optionalDate(data, 'scannedAt'),
      returnCondition: RecordConverters.optionalEnum(
        data,
        'returnCondition',
        ItemCondition.fromId,
      ),
      returnNotes: RecordConverters.optional<String>(data, 'returnNotes'),
      confirmedBy: RecordConverters.optional<String>(data, 'confirmedBy'),
    );
  }

  final String id;
  final ToolRequestKind kind;
  final String toolId;
  final String toolName;
  final String toolCode;

  /// The code on the tool's label when it was asked: the one to scan.
  final String qrCode;

  /// The technician asked to collect or return it.
  final String personnelId;

  /// The administrator who asked; the technician themselves for a request
  /// of their own ([isOwn]).
  final String requestedBy;

  final DateTime requestedAt;
  final ToolRequestStatus status;

  /// Check-Out: when the technician is to collect it.
  final DateTime? checkoutAt;

  /// Check-Out: when it is expected back. Check-In: when it is to be back.
  final DateTime? dueAt;

  /// Check-Out: when an uncollected request lapses.
  final DateTime? expiresAt;

  /// Check-Out: what the tool is for.
  final String? purpose;

  /// The administrator's instructions or message.
  final String? message;

  final String? workOrderId;

  /// Check-Out: the loan its confirmation opened. Check-In: the loan to
  /// close.
  final String? loanId;

  /// When GSU confirmed the hand-over (before 2026-12-13, when the
  /// technician's scan did).
  final DateTime? confirmedAt;

  /// When it was cancelled or lapsed.
  final DateTime? closedAt;

  /// The administrator who cancelled or declined it; null when it lapsed.
  final String? closedBy;

  /// Why GSU declined it (2026-12-16), as the technician reads it.
  final String? closeReason;

  /// When the technician scanned the tool.
  final DateTime? scannedAt;

  /// Check-In: the condition it came back in, as the technician said and
  /// GSU confirmed.
  final ItemCondition? returnCondition;

  /// Check-In: the technician's note on handing it back.
  final String? returnNotes;

  /// The administrator who confirmed the hand-over.
  final String? confirmedBy;

  /// Waiting for the technician to scan the tool.
  bool get isPending => status == ToolRequestStatus.pending;

  /// Scanned by the technician; waiting for GSU to confirm.
  bool get isScanned => status == ToolRequestStatus.scanned;

  /// Still waiting for someone: the technician or GSU.
  bool get isOpen => isPending || isScanned;

  /// Started by the technician rather than asked by GSU: a tool taken off
  /// the shelf by scanning it, or handed back unasked.
  bool get isOwn => requestedBy == personnelId;

  /// How it stands at [now]. Overdue and lapsed are read from the clock,
  /// so they show the moment they are true, before the database's sweep
  /// has marked them.
  ToolTransactionStatus statusAt(DateTime now) => switch ((kind, status)) {
    (ToolRequestKind.checkOut, ToolRequestStatus.pending) =>
      expiresAt != null && !now.isBefore(expiresAt!)
          ? ToolTransactionStatus.expired
          : ToolTransactionStatus.pendingConfirmation,
    (ToolRequestKind.checkOut, ToolRequestStatus.confirmed) =>
      ToolTransactionStatus.borrowed,
    (ToolRequestKind.checkIn, ToolRequestStatus.pending) =>
      dueAt != null && now.isAfter(dueAt!)
          ? ToolTransactionStatus.overdue
          : ToolTransactionStatus.awaitingReturn,
    (ToolRequestKind.checkIn, ToolRequestStatus.confirmed) =>
      ToolTransactionStatus.returned,
    (_, ToolRequestStatus.scanned) => ToolTransactionStatus.awaitingGsu,
    (ToolRequestKind.checkOut, ToolRequestStatus.cancelled)
        when scannedAt != null =>
      ToolTransactionStatus.declined,
    (_, ToolRequestStatus.cancelled) => ToolTransactionStatus.cancelled,
    (_, ToolRequestStatus.expired) => ToolTransactionStatus.expired,
  };

  Map<String, dynamic> toFields() => {
    'kind': kind.id,
    'toolId': toolId,
    'toolName': toolName,
    'toolCode': toolCode,
    'qrCode': qrCode,
    'personnelId': personnelId,
    'requestedBy': requestedBy,
    'requestedAt': requestedAt,
    'status': status.id,
    'checkoutAt': checkoutAt,
    'dueAt': dueAt,
    'expiresAt': expiresAt,
    'purpose': purpose,
    'message': message,
    'workOrderId': workOrderId,
    'loanId': loanId,
    'confirmedAt': confirmedAt,
    'closedAt': closedAt,
    'closedBy': closedBy,
    'closeReason': closeReason,
    'scannedAt': scannedAt,
    'returnCondition': returnCondition?.id,
    'returnNotes': returnNotes,
    'confirmedBy': confirmedBy,
  };

  @override
  String toString() =>
      'ToolRequest(id: $id, ${kind.id} $toolName for $personnelId, '
      '${status.id})';
}
