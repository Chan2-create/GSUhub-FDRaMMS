// GSUhub's demo data (Objective 1: Supabase).
//
//     dart run tool/seed.dart sql    writes supabase/seed.sql
//     dart run tool/seed.dart auth   creates the sign-in accounts in the
//                                    Firebase Auth emulator
//
// The data lives in Postgres now, and `supabase db reset` loads
// supabase/seed.sql after the migrations. This script is where that data is
// written down: edit it here and regenerate, so the file and the sign-in
// accounts keep the same uids. Sign-in stays with Firebase, so its accounts
// go to the Auth emulator.
//
// LOCAL ONLY. `sql` writes a file and touches no database; `auth` talks to
// the Auth emulator on localhost and refuses to run if it is not there. No
// code path reaches a live project.

import 'dart:convert';
import 'dart:io';

import 'package:gsuhub/core/enums/notification_type.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/features/notifications/data/models/personnel_notice.dart';
import 'package:gsuhub/features/notifications/data/models/report_notice.dart';

const String projectId = 'gsuhub-dorsu';

/// The Auth emulator, overridable through the standard Firebase variable.
/// Windows reserves shifting TCP ranges at boot (`netsh interface ipv4 show
/// excludedportrange protocol=tcp`), which can make 9099 unbindable.
final String authHost =
    Platform.environment['FIREBASE_AUTH_EMULATOR_HOST'] ?? 'localhost:9099';

Future<void> main(List<String> args) async {
  final mode = args.isEmpty ? 'sql' : args.first;
  if (mode != 'sql' && mode != 'auth') {
    stderr.writeln('Usage: dart run tool/seed.dart [sql|auth]');
    exitCode = 64;
    return;
  }
  if (mode == 'auth' && !await _authEmulatorReachable()) {
    stderr
      ..writeln('Could not reach the Firebase Auth emulator at $authHost.')
      ..writeln('Start it first:  firebase emulators:start --only auth');
    exitCode = 1;
    return;
  }
  stdout.writeln('GSUhub demo data ($mode)...');

  await _seedUsers();
  await _seedFacilities();
  await _seedAssets();
  await _seedInventory();
  await _seedTools();
  await _seedConfig();
  await _seedDamageReports();
  await _seedWorkOrders();
  await _seedPersonnelWork();
  await _seedMaterialRequests();
  await _seedHistory();
  await _seedAuditLogs();
  await _seedAdminNotices();
  stdout.writeln(
    '  notifications: $_notices (one per move a reporter is told of; '
    'older than two days already read)',
  );

  if (mode == 'sql') {
    final file = File('supabase/seed.sql');
    file.writeAsStringSync(_renderSql());
    stdout.writeln('\nWrote ${file.path} (${_docs.length} rows).');
    return;
  }

  await _createAuthAccounts();
  if (_failures > 0) {
    stderr
      ..writeln()
      ..writeln(
        '$_failures account(s) FAILED — the Auth emulator is not fully '
        'seeded. See the errors above.',
      );
    exitCode = 1;
    return;
  }

  stdout
    ..writeln()
    ..writeln('Done. Sign in at the app with any of:')
    ..writeln('  admin@dorsu.edu.ph      / password123  (GSU Administrator)')
    ..writeln('  faculty@dorsu.edu.ph    / password123  (Faculty/Staff)')
    ..writeln('  personnel@dorsu.edu.ph  / password123  (Maintenance)')
    ..writeln()
    ..writeln('  liza.tan@dorsu.edu.ph   / password123  is a faculty sign-up')
    ..writeln('  still awaiting approval: approve it from User Accounts.')
    ..writeln()
    ..writeln('Data: supabase db reset (loads supabase/seed.sql).');
}

// --- users -------------------------------------------------------------

/// Fixed uids so seeded Firestore documents and Auth accounts line up, and
/// so damage reports can reference their reporter without a lookup.
const String adminUid = 'seed-admin-0001';
const String facultyUid = 'seed-faculty-0001';
const String personnelUid = 'seed-personnel-0001';
const String personnelPlumberUid = 'seed-personnel-0002';

// Objective 2.C: enough accounts that Personnel and User Accounts show
// every state they can draw — on leave, deactivated, each role.
const String personnelStructuralUid = 'seed-personnel-0003';
const String personnelCarpenterUid = 'seed-personnel-0004';
const String personnelGeneralUid = 'seed-personnel-0005';
const String personnelAirconUid = 'seed-personnel-0006';
const String facultyCasUid = 'seed-faculty-0002';
const String facultyRegistrarUid = 'seed-faculty-0003';
const String facultyFormerUid = 'seed-faculty-0004';

// Objective 3.A: a faculty member who signed themselves up and is waiting
// for an administrator, so User Accounts has a request to approve and the
// faculty sign-in has an account to refuse with "awaiting approval".
const String facultyPendingUid = 'seed-faculty-0005';

/// Names and trades of the personnel the seeded work orders go to, as an
/// `assigned` timeline entry records them (Objective 3.B).
const Map<String, (String, String)> _personnel = {
  personnelUid: ('Marcus Wright', 'electrical'),
  personnelPlumberUid: ('Juan Luna', 'plumbing'),
  personnelStructuralUid: ('Rosa Villanueva', 'structural'),
  personnelCarpenterUid: ('Pedro Reyes', 'carpentry'),
  personnelGeneralUid: ('Liza Mendoza', 'generalMaintenance'),
  personnelAirconUid: ('Carlo Bato', 'airConditioning'),
};
const String secondAdminUid = 'seed-admin-0002';

Future<void> _seedUsers() async {
  final accounts = [
    (adminUid, 'admin@dorsu.edu.ph'),
    (facultyUid, 'faculty@dorsu.edu.ph'),
    (personnelUid, 'personnel@dorsu.edu.ph'),
    (personnelPlumberUid, 'plumber@dorsu.edu.ph'),
  ];

  for (final (uid, email) in accounts) {
    await _createAuthUser(uid: uid, email: email, password: 'password123');
  }

  await _writeDoc('users', adminUid, {
    'fullName': _str('Ramon Dela Cruz'),
    'email': _str('admin@dorsu.edu.ph'),
    'role': _str('admin'),
    'accountStatus': _str('active'),
    'department': _str('General Services Unit'),
    'contactNumber': _str('09171234567'),
    'activeTaskCount': _int(0),
    'createdAt': _now(),
    'updatedAt': _now(),
  });

  await _writeDoc('users', facultyUid, {
    'fullName': _str('Maria Santos'),
    'email': _str('faculty@dorsu.edu.ph'),
    'role': _str('requestor'),
    'accountStatus': _str('active'),
    'department': _str('College of Engineering'),
    'contactNumber': _str('09171234568'),
    'activeTaskCount': _int(0),
    'createdAt': _now(),
    'updatedAt': _now(),
  });

  await _writeDoc('users', personnelUid, {
    'fullName': _str('Marcus Wright'),
    'email': _str('personnel@dorsu.edu.ph'),
    'role': _str('maintenancePersonnel'),
    'accountStatus': _str('active'),
    'department': _str('General Services Unit'),
    'specialization': _str('electrical'),
    'availability': _str('available'),
    // Matches the two open work orders seeded against this account (wo-0003
    // and wo-0013); a count that disagrees with the board is the first
    // thing an assigner distrusts.
    'activeTaskCount': _int(2),
    'createdAt': _now(),
    'updatedAt': _now(),
  });

  await _writeDoc('users', personnelPlumberUid, {
    'fullName': _str('Juan Luna'),
    'email': _str('plumber@dorsu.edu.ph'),
    'role': _str('maintenancePersonnel'),
    'accountStatus': _str('active'),
    'department': _str('General Services Unit'),
    'specialization': _str('plumbing'),
    'availability': _str('busy'),
    'activeTaskCount': _int(1),
    'createdAt': _now(),
    'updatedAt': _now(),
  });

  // uid, name, email, role, status, department, trade, availability
  final more = [
    (
      personnelStructuralUid,
      'Rosa Villanueva',
      'structural@dorsu.edu.ph',
      'maintenancePersonnel',
      'active',
      'General Services Unit',
      'structural',
      'available',
    ),
    // On leave: the one status an administrator sets by hand.
    (
      personnelCarpenterUid,
      'Pedro Reyes',
      'carpenter@dorsu.edu.ph',
      'maintenancePersonnel',
      'active',
      'General Services Unit',
      'carpentry',
      'onLeave',
    ),
    (
      personnelGeneralUid,
      'Liza Mendoza',
      'general@dorsu.edu.ph',
      'maintenancePersonnel',
      'active',
      'General Services Unit',
      'generalMaintenance',
      'available',
    ),
    // Deactivated, so User Accounts has an inactive row to grey out and
    // Personnel has an account it must leave out.
    (
      personnelAirconUid,
      'Carlo Bato',
      'aircon@dorsu.edu.ph',
      'maintenancePersonnel',
      'inactive',
      'General Services Unit',
      'airConditioning',
      'available',
    ),
    (
      facultyCasUid,
      'Ana Gomez',
      'ana.gomez@dorsu.edu.ph',
      'requestor',
      'active',
      'College of Arts and Sciences',
      null,
      null,
    ),
    (
      facultyRegistrarUid,
      'Paolo Garcia',
      'paolo.garcia@dorsu.edu.ph',
      'requestor',
      'active',
      "Registrar's Office",
      null,
      null,
    ),
    (
      facultyFormerUid,
      'Grace Lim',
      'grace.lim@dorsu.edu.ph',
      'requestor',
      'inactive',
      'Office of Student Affairs',
      null,
      null,
    ),
    (
      secondAdminUid,
      'Elena Cruz',
      'elena.cruz@dorsu.edu.ph',
      'admin',
      'active',
      'IT Services',
      null,
      null,
    ),
    // Signed up from the app: no department, as sign-up does not ask.
    (
      facultyPendingUid,
      'Liza Mae Tan',
      'liza.tan@dorsu.edu.ph',
      'requestor',
      'pending',
      null,
      null,
      null,
    ),
  ];

  for (final (uid, name, email, role, status, department, trade, availability)
      in more) {
    // A real sign-in for every account, so a password reset sent from
    // User Accounts reaches the emulator's inbox rather than failing.
    await _createAuthUser(uid: uid, email: email, password: 'password123');
    await _writeDoc('users', uid, {
      'fullName': _str(name),
      'email': _str(email),
      'role': _str(role),
      'accountStatus': _str(status),
      'department': department == null ? _null() : _str(department),
      'contactNumber': _null(),
      'specialization': trade == null ? _null() : _str(trade),
      'availability': availability == null ? _null() : _str(availability),
      // Rosa Villanueva has the one job waiting for sign-off (wo-0009).
      'activeTaskCount': _int(uid == personnelStructuralUid ? 1 : 0),
      'createdAt': _ago(const Duration(days: 150)),
      'updatedAt': _now(),
    });
  }

  stdout.writeln('  users: ${4 + more.length}');
}

// --- facilities & assets ----------------------------------------------

Future<void> _seedFacilities() async {
  // Real DOrSU buildings, so the seeded data reads plausibly during a
  // demo rather than looking like lorem ipsum.
  //
  // Several rooms per building, so the report form's Room select (3.C)
  // has a real choice to make. The first id in each building is the one
  // the seeded reports point at.
  //
  // The coordinates are points inside the main campus's outline on
  // OpenStreetMap (Guang-guang, Mati: 6.9295-6.9338 N, 126.2527-126.2567
  // E), spread out so Map View's pins sit on the campus. They are not
  // each building's surveyed position: the registry's real coordinates
  // are entered in Facilities & Equipment. (The design mock-up's
  // 7.2048, 126.5354, used until 2026-11-12, is in the sea.)
  final facilities = [
    ('fac-engineering', 'Engineering Building', 'Room 101', 6.9312, 126.2541),
    (
      'fac-engineering-203',
      'Engineering Building',
      'Room 203',
      6.9312,
      126.2541,
    ),
    (
      'fac-engineering-cl2',
      'Engineering Building',
      'Computer Laboratory 2',
      6.9312,
      126.2541,
    ),
    ('fac-library', 'Main Library', 'Level 2', 6.9318, 126.2548),
    ('fac-library-reading', 'Main Library', 'Reading Area', 6.9318, 126.2548),
    ('fac-admin', 'Administration Building', 'Office 12', 6.9322, 126.2543),
    (
      'fac-admin-records',
      'Administration Building',
      'Records Room',
      6.9322,
      126.2543,
    ),
    ('fac-science', 'Science Building', 'Laboratory 3', 6.9309, 126.2552),
    ('fac-science-lab1', 'Science Building', 'Laboratory 1', 6.9309, 126.2552),
    ('fac-gym', 'Gymnasium', 'Main Court', 6.9326, 126.2553),
  ];

  for (final (id, building, room, lat, lng) in facilities) {
    await _writeDoc('facilities', id, {
      'name': _str(building),
      'buildingName': _str(building),
      'roomIdentifier': _str(room),
      'locationDescription': _str('$building, $room'),
      'coordinates': {
        'geoPointValue': {'latitude': lat, 'longitude': lng},
      },
      'qrCode': _str('FAC-${id.toUpperCase()}'),
      'isActive': _bool(true),
      'createdAt': _now(),
      'updatedAt': _now(),
    });
  }

  stdout.writeln('  facilities: ${facilities.length}');
}

Future<void> _seedAssets() async {
  final assets = [
    ('asset-aircon-01', 'Split-Type Aircon Unit', 'fac-engineering', 'good'),
    ('asset-projector-01', 'Ceiling Projector', 'fac-engineering', 'fair'),
    ('asset-fan-01', 'Ceiling Fan', 'fac-science', 'fair'),
  ];

  for (final (id, name, facilityId, condition) in assets) {
    await _writeDoc('assets', id, {
      'name': _str(name),
      'qrCode': _str('AST-${id.toUpperCase()}'),
      'facilityId': _str(facilityId),
      'condition': _str(condition),
      'category': _str(name),
      'isActive': _bool(true),
      'createdAt': _now(),
      'updatedAt': _now(),
    });
  }

  stdout.writeln('  assets: ${assets.length}');
}

// --- inventory & tools -------------------------------------------------

/// The store's materials (Figure 15's five, and Group 43's), as they stand
/// now: id, name, category, size or pack, quantity, unit, minimum, and unit
/// cost in pesos (Objective 6.A). The floor sealant has no cost yet, so the
/// Total Stock Value card has a material to say it leaves out.
const List<(String, String, String, String, double, String, double, double?)>
_inventory = [
  (
    'inv-led-bulb',
    'LED Bulbs (60W Eq)',
    'Electrical',
    'Bulk',
    452,
    'units',
    50,
    95,
  ),
  (
    'inv-pvc-pipe',
    'PVC Pipe (2-inch)',
    'Plumbing',
    '10ft',
    12,
    'units',
    20,
    310,
  ),
  (
    'inv-hvac-filter',
    'HVAC MERV-13 Filter',
    'HVAC',
    '20x20x1',
    128,
    'units',
    25,
    450,
  ),
  (
    'inv-romex-wire',
    '12/2 ROMEX Wire',
    'Electrical',
    '250ft',
    34,
    'rolls',
    10,
    3850,
  ),
  (
    'inv-white-paint',
    'Campus White (Flat)',
    'Paint',
    '5 Gal',
    5,
    'cans',
    8,
    1650,
  ),
  (
    'inv-socket-plate',
    'Wall Socket Plate (Double)',
    'Electrical',
    'Double',
    40,
    'pcs',
    10,
    85,
  ),
  (
    'inv-insulation-tape',
    'Insulation Tape (Black)',
    'Electrical',
    '19mm',
    2,
    'rolls',
    5,
    45,
  ),
  ('inv-floor-sealant', 'Floor Sealant', 'Paint', '1 L', 6, 'cans', 4, null),
];

Future<void> _seedInventory() async {
  for (final (id, name, category, size, quantity, unit, threshold, cost)
      in _inventory) {
    await _writeDoc('inventory_items', id, {
      'name': _str(name),
      'category': _str(category),
      'specification': _str(size),
      'quantityAvailable': _double(quantity),
      'unitOfMeasurement': _str(unit),
      'storageLocation': _str('GSU Store Room A'),
      'qrCode': _str('INV-${id.toUpperCase()}'),
      'minimumThreshold': _double(threshold),
      'unitCost': cost == null ? _null() : _double(cost),
      'photoUrl': _null(),
      'condition': _null(),
      'createdAt': _now(),
      'updatedAt': _now(),
    });
  }

  // PVC pipe, white paint and insulation tape are below their minimum, so
  // the low-stock alerts have something to show without editing data.
  stdout.writeln(
    '  inventory_items: ${_inventory.length} (3 below their minimum)',
  );
}

Future<void> _seedTools() async {
  final tools = [
    (
      'tool-impact-driver',
      'TL-0824',
      'DeWalt Impact Driver 20V',
      'available',
      'excellent',
    ),
    ('tool-multimeter', 'TL-0912', 'Fluke Multimeter 179', 'available', 'good'),
    (
      'tool-hammer-drill',
      'TL-0755',
      'Hilti Rotary Hammer Drill',
      'inRepair',
      'fair',
    ),
    (
      'tool-pipe-threader',
      'TL-1102',
      'Pipe Threading Kit (Rigid)',
      'available',
      'fair',
    ),
    (
      'tool-fiber-cleaver',
      'TL-0431',
      'Fiber Optic Cleaver',
      'available',
      'excellent',
    ),
  ];

  for (final (id, code, name, status, condition) in tools) {
    await _writeDoc('tools', id, {
      'toolCode': _str(code),
      'name': _str(name),
      'status': _str(status),
      'condition': _str(condition),
      'category': _str('Power Tools'),
      'storageLocation': _str('GSU Tool Crib'),
      'qrCode': _str('TOOL-$code'),
      'createdAt': _now(),
      'updatedAt': _now(),
    });
  }

  stdout.writeln('  tools: ${tools.length}');
}

// --- config ------------------------------------------------------------

Future<void> _seedConfig() async {
  // Both weight schemes, exactly as the manuscript states them, with
  // activeScheme selecting one: the §3.4 formula's decimal weights, Chris's
  // choice (Objective 4.B, 2026-10-12). Table 3.2's integers are kept so
  // the conflict stays visible (docs/data_dictionary.md).
  await _writeDoc('config', 'prioritization', {
    'activeScheme': _str('decimalWeights'),
    'integerWeights': _map({
      'severity': _double(3),
      'safetyRisk': _double(4),
      'frequency': _double(2),
      'locationImportance': _double(3),
    }),
    'decimalWeights': _map({
      'severity': _double(0.40),
      'safetyRisk': _double(0.30),
      'frequency': _double(0.20),
      'locationImportance': _double(0.10),
    }),
    'thresholds': _map({
      'critical': _double(3.50),
      'high': _double(2.50),
      'medium': _double(1.50),
      'low': _double(1.00),
    }),
    'minRating': _int(1),
    'maxRating': _int(4),
    // The Frequency hint (4.B): reports of the same damage at the same
    // facility in the last 30 days; 2, 3 and 5 of them suggest Moderate,
    // High and Very High.
    'frequencyWindowDays': _int(30),
    'frequencyBands': _intArray([2, 3, 5]),
    'updatedAt': _now(),
    'updatedBy': _str(adminUid),
  });

  await _writeDoc('config', 'classification_rules', {
    'keywordsByCategory': _map({
      'electrical': _strArray([
        'power outage',
        'exposed wire',
        'short circuit',
        'faulty outlet',
      ]),
      'plumbing': _strArray([
        'leaking pipe',
        'clogged drain',
        'broken faucet',
        'flooding',
      ]),
      'structural': _strArray([
        'cracked wall',
        'damaged ceiling',
        'broken floor',
        'structural damage',
      ]),
      'carpentry': _strArray([
        'broken door',
        'damaged window',
        'broken chair',
        'broken cabinet',
      ]),
      'airConditioning': _strArray([
        'aircon not cooling',
        'leaking aircon',
        'ventilation issue',
      ]),
      'cleaningAndSanitation': _strArray([
        'waste buildup',
        'dirty area',
        'foul odor',
        'sanitation concern',
      ]),
      'generalMaintenance': _strArray([]),
    }),
    'caseSensitive': _bool(false),
    'updatedAt': _now(),
    'updatedBy': _str(adminUid),
  });

  await _writeDoc('config', 'duplicate_detection', {
    'enabled': _bool(true),
    'matchOnFacilityIdentifier': _bool(true),
    'matchOnLocation': _bool(true),
    'matchOnCategory': _bool(true),
    'descriptionSimilarityThreshold': _double(0.5),
    'timeWindowHours': _int(72),
    'updatedAt': _now(),
    'updatedBy': _str(adminUid),
  });

  stdout.writeln('  config: 3 documents');
}

// --- damage reports, work orders and the audit trail -------------------

/// One seeded report. Written as a class rather than a long positional
/// record because 2.B added review, assignment and scheduling fields, and
/// a nine-slot tuple stopped being readable.
class _SeededReport {
  const _SeededReport({
    required this.id,
    required this.title,
    required this.description,
    required this.facilityId,
    required this.facilityName,
    required this.requestorPriority,
    required this.status,
    required this.submittedHoursAgo,
    this.category,
    this.classifiedAutomatically = false,
    this.ratings,
    this.officialPriority,
    this.workOrderId,
    this.rejectionReason,
    this.duplicateOf,
    this.keptSeparateFrom = const [],
  });

  final String id;
  final String title;
  final String description;

  /// Null for the one report left unclassified, so the screens have a case
  /// where category is genuinely absent — assignment refuses it, and the
  /// table shows "Unclassified" rather than a blank.
  final String? category;

  /// Whether the keyword classifier found [category] in the title and
  /// description as the report was filed (Objective 4.A): true only where
  /// a Table 3.3 keyword is in the text. Elsewhere an administrator set it.
  final bool classifiedAutomatically;

  /// The administrator's Severity, Safety risk, Frequency and Location
  /// importance ratings (4.B), on each report whose official priority is
  /// set: the score they give recommends that priority, as a review would
  /// have left it.
  final (int, int, int, int)? ratings;

  final String facilityId;
  final String facilityName;
  final String requestorPriority;

  /// Set only where an administrator would have confirmed it, so both the
  /// filled and the outlined priority chip appear on screen.
  final String? officialPriority;

  final String status;
  final int submittedHoursAgo;
  final String? workOrderId;

  /// Why an administrator turned the report down, for `rejected`.
  final String? rejectionReason;

  /// The report a `merged` one was folded into.
  final String? duplicateOf;

  /// Reports an administrator ruled are not duplicates of this one (4.C).
  final List<String> keptSeparateFrom;

  bool get isReviewed => status != 'submitted' && status != 'underReview';
}

/// The geo-tag a phone would have attached, on the reports that have one:
/// a few metres from their building's seeded point, so Map View has pins
/// to show in a demo. The rest were filed without one, as the manuscript
/// allows (the geo-tag is supplementary), and Map View counts them.
const Map<String, (double, double)> _seededGeoTags = {
  'rep-0001': (6.93123, 126.25415), // Engineering Building, under review
  'rep-0002': (6.93092, 126.25517), // Science Building, assigned
  'rep-0003': (6.93178, 126.25484), // Main Library, in progress
  'rep-0006': (6.93222, 126.25426), // Administration Building, approved
  'rep-0009': (6.93086, 126.25528), // Science Building, for review
  'rep-0005': (6.93116, 126.25406), // Engineering Building, completed
};

const List<_SeededReport> _seededReports = [
  _SeededReport(
    id: 'rep-0001',
    title: 'Broken Ceiling Fan',
    description:
        'Ceiling fan in Room 101 wobbles badly and makes a loud grinding '
        'noise. The wall switch sparks like a short circuit.',
    category: 'electrical',
    classifiedAutomatically: true,
    facilityId: 'fac-engineering',
    facilityName: 'Engineering Building',
    requestorPriority: 'high',
    status: 'underReview',
    submittedHoursAgo: 5,
  ),
  _SeededReport(
    id: 'rep-0002',
    title: 'Leaking Pipe Under Sink',
    description:
        'Water is pooling under the sink in Science Laboratory 3. The floor '
        'is slippery and it has been getting worse since yesterday.',
    category: 'plumbing',
    classifiedAutomatically: true,
    // 0.40×4 + 0.30×4 + 0.20×2 + 0.10×3 = 3.50: Critical. Frequency 2:
    // rep-0007 is plumbing at the same building.
    ratings: (4, 4, 2, 3),
    // Plumbing at the same building within 72 hours, so the two were
    // flagged as possible duplicates; a leaking pipe and a clogged drain
    // are two jobs, and the administrator kept them separate.
    keptSeparateFrom: ['rep-0007'],
    facilityId: 'fac-science',
    facilityName: 'Science Building',
    requestorPriority: 'critical',
    officialPriority: 'critical',
    status: 'assigned',
    submittedHoursAgo: 26,
    workOrderId: 'wo-0002',
  ),
  _SeededReport(
    id: 'rep-0003',
    title: 'Flickering Lights',
    description:
        'Lights in the library study area flicker constantly. Possibly a '
        'ballast issue.',
    category: 'electrical',
    // 1.90: Medium. No keyword in the text: the administrator chose it.
    ratings: (2, 2, 1, 3),
    facilityId: 'fac-library',
    facilityName: 'Main Library',
    requestorPriority: 'medium',
    officialPriority: 'medium',
    status: 'inProgress',
    submittedHoursAgo: 72,
    workOrderId: 'wo-0003',
  ),
  _SeededReport(
    id: 'rep-0004',
    title: 'Aircon Not Cooling',
    description:
        'The split-type aircon in the admin office runs but does not cool '
        'the room at all.',
    category: 'airConditioning',
    classifiedAutomatically: true,
    facilityId: 'fac-admin',
    facilityName: 'Administration Building',
    requestorPriority: 'medium',
    status: 'submitted',
    submittedHoursAgo: 2,
  ),
  _SeededReport(
    id: 'rep-0005',
    title: 'Cracked Wall Near Stairwell',
    description:
        'A crack has appeared along the wall beside the west stairwell. It '
        'runs about a metre.',
    category: 'structural',
    classifiedAutomatically: true,
    // 2.50: High, on the band's edge.
    ratings: (3, 3, 1, 2),
    facilityId: 'fac-engineering',
    facilityName: 'Engineering Building',
    requestorPriority: 'high',
    officialPriority: 'high',
    status: 'completed',
    submittedHoursAgo: 288,
    workOrderId: 'wo-0005',
  ),
  // The three below are approved and unassigned: without them the Task
  // Assignment queue is empty and the screen cannot be demonstrated.
  _SeededReport(
    id: 'rep-0006',
    title: 'Broken Door Handle',
    description:
        'The handle on the admin office door has come away from the frame '
        'and no longer latches.',
    category: 'carpentry',
    classifiedAutomatically: true,
    // 1.10: Low.
    ratings: (1, 1, 1, 2),
    facilityId: 'fac-admin',
    facilityName: 'Administration Building',
    requestorPriority: 'low',
    officialPriority: 'low',
    status: 'approved',
    submittedHoursAgo: 8,
  ),
  _SeededReport(
    id: 'rep-0007',
    title: 'Clogged Drain in Laboratory 2',
    description:
        'The floor drain backs up whenever the sink is used. Standing water '
        'by the end of the afternoon.',
    category: 'plumbing',
    classifiedAutomatically: true,
    // Approved before 4.C, with no official priority: Task Assignment sends
    // it to its page to be reviewed first.
    keptSeparateFrom: ['rep-0002'],
    facilityId: 'fac-science',
    facilityName: 'Science Building',
    requestorPriority: 'high',
    status: 'approved',
    submittedHoursAgo: 30,
  ),
  _SeededReport(
    id: 'rep-0008',
    title: 'Ceiling Stain Spreading',
    description:
        'A brown stain on the library ceiling has grown since last week. '
        'Unclear whether it is a roof leak or a pipe.',
    facilityId: 'fac-library',
    facilityName: 'Main Library',
    requestorPriority: 'medium',
    status: 'approved',
    submittedHoursAgo: 20,
  ),
  // Objective 3.B: the stages the reports above never reach, so the
  // faculty timeline can be seen in every one of them.
  _SeededReport(
    id: 'rep-0009',
    title: 'Loose Ceiling Panel',
    description:
        'A ceiling panel above the Science Building lobby sags at one '
        'corner and moves when the door slams.',
    category: 'structural',
    // 2.10: Medium, below the requestor's High.
    ratings: (2, 3, 1, 2),
    facilityId: 'fac-science',
    facilityName: 'Science Building',
    requestorPriority: 'high',
    officialPriority: 'medium',
    status: 'forReview',
    submittedHoursAgo: 120,
    workOrderId: 'wo-0009',
  ),
  _SeededReport(
    id: 'rep-0010',
    title: 'Projector Mount Rattling',
    description:
        'The projector in Engineering Room 204 rattles on its ceiling mount '
        'whenever it is switched on.',
    category: 'electrical',
    facilityId: 'fac-engineering',
    facilityName: 'Engineering Building',
    requestorPriority: 'low',
    status: 'rejected',
    submittedHoursAgo: 50,
    rejectionReason:
        'Projectors are serviced by the ICT Office, not the General '
        'Services Unit. Please raise this with ICT.',
  ),
  _SeededReport(
    id: 'rep-0011',
    title: 'Noisy Fan in Room 101',
    description:
        'The ceiling fan in Engineering Room 101 grinds loudly when it '
        'runs at full speed.',
    category: 'electrical',
    facilityId: 'fac-engineering',
    facilityName: 'Engineering Building',
    requestorPriority: 'medium',
    status: 'merged',
    submittedHoursAgo: 4,
    duplicateOf: 'rep-0001',
  ),
  // Objective 5: assigned to personnel@ this morning and not yet started,
  // so "Start work" can be tried. At the Administration Building, where no
  // other electrical report is open, so it is flagged as nobody's
  // duplicate.
  _SeededReport(
    id: 'rep-0013',
    title: 'Sparking Wall Outlet',
    description:
        'The wall outlet beside the registrar counter sparks whenever '
        'anything is plugged in. Possibly a faulty outlet.',
    category: 'electrical',
    classifiedAutomatically: true,
    // 0.40×3 + 0.30×4 + 0.20×1 + 0.10×2 = 2.80: High.
    ratings: (3, 4, 1, 2),
    facilityId: 'fac-admin',
    facilityName: 'Administration Building',
    requestorPriority: 'high',
    officialPriority: 'high',
    status: 'assigned',
    submittedHoursAgo: 10,
    workOrderId: 'wo-0013',
  ),
  _SeededReport(
    id: 'rep-0012',
    title: 'Faded Room Signage',
    description:
        'The room number signs along the Administration Building corridor '
        'have faded and are hard to read.',
    category: 'generalMaintenance',
    facilityId: 'fac-admin',
    facilityName: 'Administration Building',
    requestorPriority: 'low',
    status: 'archived',
    submittedHoursAgo: 400,
  ),
];

Future<void> _seedDamageReports() async {
  for (final report in _seededReports) {
    final ratings = report.ratings;
    final score = ratings == null ? null : _scoreOf(ratings);
    await _writeDoc('damage_reports', report.id, {
      'reporterId': _str(facultyUid),
      'reporterName': _str('Maria Santos'),
      'title': _str(report.title),
      'description': _str(report.description),
      'category': report.category == null ? _null() : _str(report.category!),
      'classifiedAutomatically': _bool(report.classifiedAutomatically),
      'facilityId': _str(report.facilityId),
      'facilityName': _str(report.facilityName),
      'locationDescription': _str(report.facilityName),
      'photoUrls': _strArray([]),
      'requestorPriority': _str(report.requestorPriority),
      'status': _str(report.status),
      // Every remaining nullable key DamageReport.toFirestore() writes,
      // written here as an explicit null so a seeded document has the same
      // shape as one the app creates. Omitting `duplicateOf` made all five
      // seeded reports invisible to the dashboard, whose queue filters on
      // `duplicateOf == null` — a document missing the field does not match.
      'assetId': _null(),
      'coordinates': switch (_seededGeoTags[report.id]) {
        (final lat, final lng) => {
          'geoPointValue': {'latitude': lat, 'longitude': lng},
        },
        null => _null(),
      },
      // Rated by an administrator in review (Objective 4.B), on the
      // reports whose official priority is set; null on the rest.
      'severityRating': ratings == null ? _null() : _int(ratings.$1),
      'safetyRiskRating': ratings == null ? _null() : _int(ratings.$2),
      'frequencyRating': ratings == null ? _null() : _int(ratings.$3),
      'locationImportanceRating': ratings == null ? _null() : _int(ratings.$4),
      'priorityScore': score == null ? _null() : _double(score),
      'recommendedPriority': score == null ? _null() : _str(_levelFor(score)),
      'officialPriority': report.officialPriority == null
          ? _null()
          : _str(report.officialPriority!),
      'duplicateOf': report.duplicateOf == null
          ? _null()
          : _str(report.duplicateOf!),
      'dismissedDuplicateIds': _strArray(report.keptSeparateFrom),
      'workOrderId': report.workOrderId == null
          ? _null()
          : _str(report.workOrderId!),
      'reviewedBy': report.isReviewed ? _str(adminUid) : _null(),
      'reviewedAt': report.isReviewed
          ? _ago(Duration(hours: report.submittedHoursAgo - 1))
          : _null(),
      'rejectionReason': report.rejectionReason == null
          ? _null()
          : _str(report.rejectionReason!),
      'submittedAt': _ago(Duration(hours: report.submittedHoursAgo)),
      'updatedAt': _now(),
    });
    await _seedReviewTimeline(report);
  }

  // Objective 3.A: one report filed by somebody else, so signing in as
  // faculty@ shows My Reports leaving it out.
  await _writeDoc('damage_reports', 'rep-ana-0001', {
    'reporterId': _str(facultyCasUid),
    'reporterName': _str('Ana Gomez'),
    'title': _str('Projector will not turn on'),
    'description': _str(
      'The ceiling projector in the reading area shows no power light.',
    ),
    'category': _null(),
    'classifiedAutomatically': _bool(false),
    'requestorCategory': _str('electrical'),
    'facilityId': _str('fac-library-reading'),
    'facilityName': _str('Main Library'),
    'locationDescription': _str('Main Library, Reading Area'),
    'photoUrls': _strArray([]),
    'requestorPriority': _str('medium'),
    'status': _str('submitted'),
    'assetId': _null(),
    'coordinates': _null(),
    'severityRating': _null(),
    'safetyRiskRating': _null(),
    'frequencyRating': _null(),
    'locationImportanceRating': _null(),
    'priorityScore': _null(),
    'recommendedPriority': _null(),
    'officialPriority': _null(),
    'duplicateOf': _null(),
    'dismissedDuplicateIds': _strArray([]),
    'workOrderId': _null(),
    'reviewedBy': _null(),
    'reviewedAt': _null(),
    'rejectionReason': _null(),
    'submittedAt': _ago(const Duration(hours: 5)),
    'updatedAt': _now(),
  });
  await _writeStep(
    'rep-ana-0001',
    1,
    'submitted',
    _ago(const Duration(hours: 5)),
    changedBy: facultyCasUid,
    notify: (
      recipientId: facultyCasUid,
      reportTitle: 'Projector will not turn on',
      mergedInto: null,
    ),
  );

  // Objective 4.C: the same fan in Room 101, filed by somebody else three
  // hours ago. "short circuit" classifies it Electrical on the phone, and
  // it is flagged as a possible duplicate of rep-0001: the same facility
  // and damage type, filed within 72 hours.
  await _writeDoc('damage_reports', 'rep-ana-0002', {
    'reporterId': _str(facultyCasUid),
    'reporterName': _str('Ana Gomez'),
    'title': _str('Ceiling fan sparking in Room 101'),
    'description': _str(
      'The fan in Room 101 grinds and its switch gives off sparks. Could be '
      'a short circuit.',
    ),
    'category': _str('electrical'),
    'classifiedAutomatically': _bool(true),
    'requestorCategory': _str('electrical'),
    'facilityId': _str('fac-engineering'),
    'facilityName': _str('Engineering Building'),
    'locationDescription': _str('Engineering Building, Room 101'),
    'photoUrls': _strArray([]),
    'requestorPriority': _str('high'),
    'status': _str('submitted'),
    'assetId': _null(),
    'coordinates': _null(),
    'severityRating': _null(),
    'safetyRiskRating': _null(),
    'frequencyRating': _null(),
    'locationImportanceRating': _null(),
    'priorityScore': _null(),
    'recommendedPriority': _null(),
    'officialPriority': _null(),
    'duplicateOf': _null(),
    'dismissedDuplicateIds': _strArray([]),
    'workOrderId': _null(),
    'reviewedBy': _null(),
    'reviewedAt': _null(),
    'rejectionReason': _null(),
    'submittedAt': _ago(const Duration(hours: 3)),
    'updatedAt': _now(),
  });
  await _writeStep(
    'rep-ana-0002',
    1,
    'submitted',
    _ago(const Duration(hours: 3)),
    changedBy: facultyCasUid,
    notify: (
      recipientId: facultyCasUid,
      reportTitle: 'Ceiling fan sparking in Room 101',
      mergedInto: null,
    ),
  );

  stdout.writeln(
    '  damage_reports: ${_seededReports.length + 2} '
    '(3 approved and awaiting assignment, of which rep-0007 and the '
    'unclassified rep-0008 still need their type and priority reviewed; '
    '1 each rejected, merged and archived; 2 filed by another faculty '
    'member; 1 possible duplicate, rep-ana-0002 of rep-0001), each with '
    'its status history',
  );
}

/// The §3.4 formula with the weights Chris chose (Objective 4.B), rounded
/// to two decimals as the app's PriorityScorer rounds it.
double _scoreOf((int, int, int, int) ratings) {
  final (severity, safetyRisk, frequency, locationImportance) = ratings;
  final score =
      0.40 * severity +
      0.30 * safetyRisk +
      0.20 * frequency +
      0.10 * locationImportance;
  return (score * 100).roundToDouble() / 100;
}

/// Table 3.5's band for [score].
String _levelFor(double score) => switch (score) {
  >= 3.50 => 'critical',
  >= 2.50 => 'high',
  >= 1.50 => 'medium',
  _ => 'low',
};

/// The first part of a seeded report's timeline (Objective 3.B): filed,
/// reviewed, and the administrator's decision. Work-order stages are
/// appended by [_seedWorkOrders], numbered on from 4.
Future<void> _seedReviewTimeline(_SeededReport report) async {
  final filed = report.submittedHoursAgo;
  Map<String, Object?> at(double hoursAgo) =>
      _ago(Duration(minutes: (hoursAgo * 60).round()));
  final notify = _notifyOf(report);

  await _writeStep(
    report.id,
    1,
    'submitted',
    at(filed.toDouble()),
    changedBy: facultyUid,
    notify: notify,
  );
  if (report.status == 'submitted') return;

  await _writeStep(
    report.id,
    2,
    'underReview',
    at(filed - 0.5),
    notify: notify,
  );
  if (report.status == 'underReview') return;

  // The decision, at the report's reviewedAt.
  final decision = switch (report.status) {
    'rejected' || 'merged' || 'archived' => report.status,
    _ => 'approved',
  };
  await _writeStep(
    report.id,
    3,
    decision,
    at(filed - 1.0),
    note: report.rejectionReason,
    notify: notify,
  );
}

/// Who a seeded report's notifications go to, and what they name.
typedef _Notify = ({
  String recipientId,
  String reportTitle,
  String? mergedInto,
});

_Notify _notifyOf(_SeededReport report) => (
  recipientId: facultyUid,
  reportTitle: report.title,
  mergedInto: report.duplicateOf,
);

/// Notices older than this are seeded already read, so Alerts shows both
/// states, with unread ones in Today and Earlier alike.
const Duration _seededReadAfter = Duration(hours: 48);

/// Writes one status history entry the way the app's repositories do
/// (Objective 3.B) and, given [notify], the reporter's notification for it
/// when the move is one they are told of — in the app's own wording
/// (`ReportNotice`). Fixed ids, so a re-run overwrites rather than
/// doubling the timeline or the Alerts list.
Future<void> _writeStep(
  String reportId,
  int step,
  String status,
  Map<String, Object?> at, {
  String changedBy = adminUid,
  String? note,
  String? personnelUid,
  _Notify? notify,
}) async {
  final person = personnelUid == null ? null : _personnel[personnelUid];
  await _writeDoc('damage_reports/$reportId/status_history', 'h$step', {
    'status': _str(status),
    'changedAt': at,
    'changedBy': _str(changedBy),
    'note': note == null ? _null() : _str(note),
    'personnelName': person == null ? _null() : _str(person.$1),
    'personnelSpecialization': person == null ? _null() : _str(person.$2),
  });

  if (notify == null) return;
  final notice = ReportNotice.forMove(
    to: ReportStatus.fromId(status),
    reportTitle: notify.reportTitle,
    personnelName: person?.$1,
    reason: note,
    mergedInto: notify.mergedInto,
  );
  if (notice == null) return;

  final created = DateTime.parse(at['timestampValue']! as String);
  final isRead = DateTime.now().toUtc().difference(created) > _seededReadAfter;
  _notices++;
  await _writeDoc('notifications', 'nt-$reportId-h$step', {
    'recipientId': _str(notify.recipientId),
    'type': _str(notice.type.id),
    'title': _str(notice.title),
    'body': _str(notice.body),
    'relatedEntityType': _str('damage_reports'),
    'relatedEntityId': _str(reportId),
    'isRead': _bool(isRead),
    'readAt': isRead ? _at(created.add(const Duration(hours: 1))) : _null(),
    'createdAt': at,
  });
}

/// How many notifications [_writeStep] seeded, for the summary line.
var _notices = 0;

/// Work orders for the three reports that have been assigned.
///
/// `wo-0002` is deliberately past its target date so the OVERDUE card has
/// something to count, and `wo-0005` completed this morning so COMPLETED
/// TODAY is not zero.
Future<void> _seedWorkOrders() async {
  final workOrders = [
    (
      'wo-0002',
      'rep-0002',
      'plumbing',
      'critical',
      'pending',
      personnelPlumberUid,
      24,
      -48,
      false,
    ),
    (
      'wo-0003',
      'rep-0003',
      'electrical',
      'medium',
      'inProgress',
      personnelUid,
      48,
      48,
      false,
    ),
    (
      'wo-0005',
      'rep-0005',
      'structural',
      'high',
      'completed',
      personnelUid,
      240,
      24,
      true,
    ),
    // Done and waiting for the administrator's sign-off (3.B).
    (
      'wo-0009',
      'rep-0009',
      'structural',
      'medium',
      'forReview',
      personnelStructuralUid,
      96,
      24,
      false,
    ),
    // Objective 5: personnel@'s work not yet started.
    (
      'wo-0013',
      'rep-0013',
      'electrical',
      'high',
      'pending',
      personnelUid,
      6,
      24,
      false,
    ),
  ];

  for (final (
        id,
        reportId,
        category,
        priority,
        status,
        assignee,
        createdHoursAgo,
        scheduledInHours,
        isCompleted,
      )
      in workOrders) {
    final report = _seededReports.firstWhere(
      (candidate) => candidate.id == reportId,
    );

    await _writeDoc('work_orders', id, {
      'reportIds': _strArray([reportId]),
      'title': _str(report.title),
      'description': _str(report.description),
      'category': _str(category),
      'priority': _str(priority),
      'status': _str(status),
      'assignedPersonnelIds': _strArray([assignee]),
      'facilityId': _str(report.facilityId),
      'facilityName': _str(report.facilityName),
      'adminNotes': _null(),
      'scheduledFor': _ago(Duration(hours: -scheduledInHours)),
      'startedAt': status == 'pending'
          ? _null()
          : _ago(Duration(hours: createdHoursAgo - 4)),
      'completedAt': isCompleted ? _ago(const Duration(hours: 3)) : _null(),
      'createdBy': _str(adminUid),
      'createdAt': _ago(Duration(hours: createdHoursAgo)),
      'updatedAt': _now(),
    });

    // The rest of the report's timeline, after _seedReviewTimeline's three.
    final notify = _notifyOf(report);
    await _writeStep(
      reportId,
      4,
      'assigned',
      _ago(Duration(hours: createdHoursAgo)),
      personnelUid: assignee,
      notify: notify,
    );
    if (status == 'pending') continue;
    await _writeStep(
      reportId,
      5,
      'inProgress',
      _ago(Duration(hours: createdHoursAgo - 4)),
      notify: notify,
    );
    if (status == 'inProgress') continue;
    await _writeStep(
      reportId,
      6,
      'forReview',
      _ago(Duration(hours: isCompleted ? 5 : 6)),
      notify: notify,
    );
    if (status == 'forReview') continue;
    await _writeStep(
      reportId,
      7,
      'completed',
      _ago(const Duration(hours: 3)),
      notify: notify,
    );
  }

  stdout.writeln(
    '  work_orders: ${workOrders.length} (1 overdue, 1 awaiting sign-off, '
    '1 not yet started)',
  );
}

/// Objective 5: the personnel app's working day. personnel@ (Marcus
/// Wright) has wo-0003 under way, with a task done this morning, one in
/// progress and two more due today, another tomorrow, 4 LED bulbs recorded
/// as used and the multimeter out; wo-0013 waits to be started, with a
/// task due today that starts it when ticked. wo-0009 (Rosa Villanueva)
/// has its accomplishment report waiting for sign-off in the console, and
/// wo-0005 one signed off. Every work order's first task is the job itself,
/// as assignment now creates it.
Future<void> _seedPersonnelWork() async {
  final now = DateTime.now();
  DateTime today(int hour) => DateTime(now.year, now.month, now.day, hour);
  DateTime inDays(int days, int hour) =>
      DateTime(now.year, now.month, now.day + days, hour);

  final tasks = [
    (
      'task-0002-1',
      'wo-0002',
      'Leaking Pipe Under Sink',
      'Science Building',
      personnelPlumberUid,
      'pending',
      inDays(-1, 12),
      null,
      24,
    ),
    (
      'task-0003-1',
      'wo-0003',
      'Flickering Lights',
      'Main Library',
      personnelUid,
      'completed',
      today(9),
      2,
      48,
    ),
    (
      'task-0003-2',
      'wo-0003',
      'Replace the ballast in the study area fixtures',
      'The two fixtures over the study tables.',
      personnelUid,
      'inProgress',
      today(12),
      null,
      30,
    ),
    (
      'task-0003-3',
      'wo-0003',
      'Test every fixture on the circuit',
      null,
      personnelUid,
      'pending',
      today(15),
      null,
      30,
    ),
    (
      'task-0003-4',
      'wo-0003',
      'Label the breaker in the library panel',
      null,
      personnelUid,
      'pending',
      inDays(1, 10),
      null,
      30,
    ),
    (
      'task-0005-1',
      'wo-0005',
      'Cracked Wall Near Stairwell',
      'Engineering Building',
      personnelUid,
      'completed',
      inDays(-10, 12),
      6,
      240,
    ),
    (
      'task-0009-1',
      'wo-0009',
      'Loose Ceiling Panel',
      'Science Building',
      personnelStructuralUid,
      'completed',
      inDays(-3, 12),
      7,
      96,
    ),
    (
      'task-0013-1',
      'wo-0013',
      'Sparking Wall Outlet',
      'Administration Building',
      personnelUid,
      'pending',
      inDays(1, 12),
      null,
      6,
    ),
    (
      'task-0013-2',
      'wo-0013',
      'Switch off the circuit before opening the outlet',
      'The breaker is in the panel by the registrar office door.',
      personnelUid,
      'pending',
      today(17),
      null,
      5,
    ),
  ];

  for (final (
        id,
        workOrderId,
        title,
        description,
        assignee,
        status,
        due,
        completedHoursAgo,
        createdHoursAgo,
      )
      in tasks) {
    await _writeDoc('tasks', id, {
      'workOrderId': _str(workOrderId),
      'title': _str(title),
      'description': description == null ? _null() : _str(description),
      'assignedTo': _str(assignee),
      'status': _str(status),
      'dueDate': _at(due),
      'proofPhotoUrls': _strArray([]),
      'completedAt': completedHoursAgo == null
          ? _null()
          : _ago(Duration(hours: completedHoursAgo)),
      'createdAt': _ago(Duration(hours: createdHoursAgo)),
      'updatedAt': _now(),
    });
  }

  // Recorded on wo-0003 as used, deducted when its report is filed.
  await _writeDoc('work_orders/wo-0003/materials_used', 'inv-led-bulb', {
    'itemName': _str('LED Bulbs (60W Eq)'),
    'quantityUsed': _double(4),
    'unitOfMeasurement': _str('units'),
    'recordedBy': _str(personnelUid),
    'recordedAt': _ago(const Duration(hours: 3)),
  });

  // The multimeter is out with personnel@, for wo-0003.
  await _writeDoc('tool_loans', 'loan-0001', {
    'toolId': _str('tool-multimeter'),
    'toolName': _str('Fluke Multimeter 179'),
    'borrowedBy': _str(personnelUid),
    'workOrderId': _str('wo-0003'),
    'borrowedAt': _ago(const Duration(hours: 5)),
    // Due back by the end of today: the Active Tool Loans card's "due
    // today" (Objective 6.B).
    'expectedReturnAt': _at(
      DateTime(
        DateTime.now().year,
        DateTime.now().month,
        DateTime.now().day,
        23,
        59,
      ),
    ),
    'returnedAt': _null(),
    'conditionOnBorrow': _str('good'),
    'conditionOnReturn': _null(),
    'notes': _null(),
  });
  await _writeDoc('tools', 'tool-multimeter', {
    'toolCode': _str('TL-0912'),
    'name': _str('Fluke Multimeter 179'),
    'status': _str('borrowed'),
    'condition': _str('good'),
    'category': _str('Power Tools'),
    'storageLocation': _str('GSU Tool Crib'),
    'qrCode': _str('TOOL-TL-0912'),
    'currentHolderId': _str(personnelUid),
    'currentLoanId': _str('loan-0001'),
    'createdAt': _now(),
    'updatedAt': _now(),
  });

  // Accomplishment reports: wo-0005's signed off, wo-0009's waiting.
  final reports = [
    (
      'acc-0005',
      'wo-0005',
      personnelUid,
      'Patched and sealed the crack beside the west stairwell and repainted '
          'the section. The crack is in the plaster only; the wall behind '
          'it is sound.',
      5,
      true,
    ),
    (
      'acc-0009',
      'wo-0009',
      personnelStructuralUid,
      'Re-fixed the sagging ceiling panel with four new clips and checked '
          'the panels around it. It no longer moves when the lobby door '
          'slams.',
      6,
      false,
    ),
  ];
  for (final (id, workOrderId, by, notes, hoursAgo, reviewed) in reports) {
    await _writeDoc('accomplishment_reports', id, {
      'workOrderId': _str(workOrderId),
      'submittedBy': _str(by),
      'completionNotes': _str(notes),
      'photoUrls': _strArray([]),
      'materialsUsed': {
        'arrayValue': {'values': <Object?>[]},
      },
      'inventoryDeducted': _bool(false),
      'reviewedBy': reviewed ? _str(adminUid) : _null(),
      'reviewedAt': reviewed ? _ago(const Duration(hours: 3)) : _null(),
      'submittedAt': _ago(Duration(hours: hoursAgo)),
    });
  }

  // The technicians' own notices, in the app's wording.
  final notices = [
    (
      'nt-wo-0002',
      personnelPlumberUid,
      'wo-0002',
      PersonnelNotice.workOrderAssigned(
        workOrderTitle: 'Leaking Pipe Under Sink',
        facilityName: 'Science Building',
      ),
      24,
    ),
    (
      'nt-wo-0003',
      personnelUid,
      'wo-0003',
      PersonnelNotice.workOrderAssigned(
        workOrderTitle: 'Flickering Lights',
        facilityName: 'Main Library',
      ),
      48,
    ),
    (
      'nt-task-0003-2',
      personnelUid,
      'wo-0003',
      PersonnelNotice.taskAssigned(
        taskTitle: 'Replace the ballast in the study area fixtures',
        workOrderTitle: 'Flickering Lights',
      ),
      30,
    ),
    (
      'nt-wo-0013',
      personnelUid,
      'wo-0013',
      PersonnelNotice.workOrderAssigned(
        workOrderTitle: 'Sparking Wall Outlet',
        facilityName: 'Administration Building',
      ),
      6,
    ),
    (
      'nt-task-0013-2',
      personnelUid,
      'wo-0013',
      PersonnelNotice.taskAssigned(
        taskTitle: 'Switch off the circuit before opening the outlet',
        workOrderTitle: 'Sparking Wall Outlet',
      ),
      5,
    ),
    (
      'nt-wo-0009',
      personnelStructuralUid,
      'wo-0009',
      PersonnelNotice.workOrderAssigned(
        workOrderTitle: 'Loose Ceiling Panel',
        facilityName: 'Science Building',
      ),
      96,
    ),
  ];
  for (final (id, recipient, workOrderId, notice, hoursAgo) in notices) {
    final isRead = Duration(hours: hoursAgo) > _seededReadAfter;
    final created = DateTime.now().toUtc().subtract(Duration(hours: hoursAgo));
    _notices++;
    await _writeDoc('notifications', id, {
      'recipientId': _str(recipient),
      'type': _str(notice.type.id),
      'title': _str(notice.title),
      'body': _str(notice.body),
      'relatedEntityType': _str('work_orders'),
      'relatedEntityId': _str(workOrderId),
      'isRead': _bool(isRead),
      'readAt': isRead ? _at(created.add(const Duration(hours: 1))) : _null(),
      'createdAt': _at(created),
    });
  }

  stdout.writeln(
    '  personnel work: ${tasks.length} tasks, 1 material recorded, 1 tool '
    'out, 2 accomplishment reports (wo-0009 awaiting sign-off), '
    '${notices.length} technician notices',
  );
}

/// Six months of resolved work, so Analytics has a history to chart
/// (Objective 2.C).
///
/// Every report here is completed or closed, so none of it reaches the
/// review queue, the assignment queue or anyone's workload — the live
/// demo scenario above is untouched. Generated rather than listed: the
/// spread (which trade, which building, how long each took) is
/// deterministic, so every seeded emulator draws the same charts.
/// Resolution time falls month on month, so the trend has a direction.
Future<void> _seedHistory() async {
  const trades = [
    ('electrical', personnelUid, 'Faulty wall outlet'),
    ('plumbing', personnelPlumberUid, 'Leaking faucet'),
    ('structural', personnelStructuralUid, 'Cracked floor tile'),
    ('airConditioning', personnelAirconUid, 'Aircon not cooling'),
    ('carpentry', personnelCarpenterUid, 'Broken cabinet door'),
    ('cleaningAndSanitation', personnelGeneralUid, 'Clogged restroom drain'),
    ('generalMaintenance', personnelGeneralUid, 'Loose stair handrail'),
  ];
  const buildings = [
    ('fac-engineering', 'Engineering Building'),
    ('fac-library', 'Main Library'),
    ('fac-science', 'Science Building'),
    ('fac-admin', 'Administration Building'),
    ('fac-gym', 'Gymnasium'),
  ];
  const priorities = ['low', 'medium', 'high', 'medium'];

  // Oldest month first: how many reports, and roughly how many days each
  // took from report to finished work.
  const months = [(4, 6.5), (5, 5.6), (6, 4.9), (5, 4.1), (7, 3.4), (3, 2.9)];

  final now = DateTime.now();
  var seeded = 0;
  var rated = 0;
  final used = <_Use>[];
  for (var m = 0; m < months.length; m++) {
    final (count, days) = months[m];
    final monthsAgo = months.length - 1 - m;
    final monthStart = DateTime(now.year, now.month - monthsAgo);

    for (var i = 0; i < count; i++) {
      // Spread across the month; in the current one, only days already
      // past, finished before today.
      final day = monthsAgo == 0 ? 1 + i : 2 + (i * 5) % 25;
      final submitted = monthStart.add(
        Duration(days: day - 1, hours: 8 + (i * 3) % 8),
      );
      final took = Duration(
        minutes: ((days + (i % 3 - 1) * 0.4) * Duration.minutesPerDay).round(),
      );
      final completed = submitted.add(took);
      if (!completed.isBefore(now)) continue;

      final (category, assignee, title) =
          trades[(seeded * 3 + m) % trades.length];
      final (facilityId, facilityName) =
          buildings[(seeded + m) % buildings.length];
      final priority = priorities[seeded % priorities.length];
      final suffix = '$m${i.toString().padLeft(2, '0')}';
      final reportId = 'rep-h$suffix';
      final workOrderId = 'wo-h$suffix';
      final created = submitted.add(const Duration(hours: 6));

      await _writeDoc('damage_reports', reportId, {
        'reporterId': _str(facultyUid),
        'reporterName': _str('Maria Santos'),
        'title': _str(title),
        'description': _str('$title — $facilityName.'),
        'category': _str(category),
        'classifiedAutomatically': _bool(true),
        'facilityId': _str(facilityId),
        'facilityName': _str(facilityName),
        'locationDescription': _str(facilityName),
        'photoUrls': _strArray([]),
        'requestorPriority': _str(priority),
        // Older than a month: signed off. This month: finished, not yet
        // closed.
        'status': _str(monthsAgo > 0 ? 'closed' : 'completed'),
        'assetId': _null(),
        'coordinates': _null(),
        'severityRating': _null(),
        'safetyRiskRating': _null(),
        'frequencyRating': _null(),
        'locationImportanceRating': _null(),
        'priorityScore': _null(),
        'recommendedPriority': _null(),
        'officialPriority': _str(priority),
        'duplicateOf': _null(),
        'workOrderId': _str(workOrderId),
        'reviewedBy': _str(adminUid),
        'reviewedAt': _at(submitted.add(const Duration(hours: 2))),
        'rejectionReason': _null(),
        'submittedAt': _at(submitted),
        'updatedAt': _at(completed),
      });

      await _writeDoc('work_orders', workOrderId, {
        'reportIds': _strArray([reportId]),
        'title': _str(title),
        'description': _str('$title — $facilityName.'),
        'category': _str(category),
        'priority': _str(priority),
        'status': _str('completed'),
        'assignedPersonnelIds': _strArray([assignee]),
        'facilityId': _str(facilityId),
        'facilityName': _str(facilityName),
        'adminNotes': _null(),
        'scheduledFor': _at(created.add(const Duration(days: 7))),
        'startedAt': _at(created.add(const Duration(hours: 2))),
        'completedAt': _at(completed),
        'createdBy': _str(adminUid),
        'createdAt': _at(created),
        'updatedAt': _at(completed),
      });

      // What the job used, deducted when its report was filed (6.C's
      // Most Used Materials and each material's history).
      for (final (itemId, quantity)
          in _usedBy[category] ?? const <(String, double)>[]) {
        used.add((
          at: completed.subtract(const Duration(hours: 2)),
          itemId: itemId,
          quantity: quantity + seeded % 3,
          workOrderId: workOrderId,
          by: assignee,
        ));
      }

      final steps = [
        ('submitted', submitted, facultyUid),
        ('underReview', submitted.add(const Duration(hours: 1)), adminUid),
        ('approved', submitted.add(const Duration(hours: 2)), adminUid),
        ('assigned', created, adminUid),
        ('inProgress', created.add(const Duration(hours: 2)), adminUid),
        ('forReview', completed.subtract(const Duration(hours: 2)), adminUid),
        ('completed', completed, adminUid),
        // Closed by the requestor's rating (Objective 3.C).
        if (monthsAgo > 0)
          ('closed', completed.add(const Duration(days: 1)), facultyUid),
      ];
      for (final (n, (status, moment, by)) in steps.indexed) {
        await _writeStep(
          reportId,
          n + 1,
          status,
          _at(moment),
          changedBy: by,
          personnelUid: status == 'assigned' ? assignee : null,
        );
      }

      // The rating that closed it, filed under the report's id as the app
      // files it. The three ratings vary independently (§1.5).
      if (monthsAgo > 0) {
        await _writeDoc('feedback', reportId, {
          'workOrderId': _str(workOrderId),
          'reportId': _str(reportId),
          'submittedBy': _str(facultyUid),
          'responseTimeRating': _int(const [4, 5, 3, 4, 2, 5, 4][seeded % 7]),
          'serviceQualityRating': _int(
            const [5, 4, 4, 5, 3, 5, 4][(seeded + 2) % 7],
          ),
          'overallSatisfactionRating': _int(
            const [4, 5, 4, 4, 3, 5, 5][(seeded + 4) % 7],
          ),
          'comments': switch (seeded % 3) {
            0 => _str('Fixed quickly and cleaned up after. Thank you.'),
            1 => _str('Good repair, but it took a while to get started.'),
            _ => _null(),
          },
          'submittedAt': _at(completed.add(const Duration(days: 1))),
        });
        rated++;
      }
      seeded++;
    }
  }

  await _seedLedger(used);

  stdout
    ..writeln('  history: $seeded resolved reports over six months')
    ..writeln(
      '  feedback: $rated ratings, one per closed report; '
      'rep-0005 is completed and still unrated',
    );
}

/// A material used on a finished job in the history.
typedef _Use = ({
  DateTime at,
  String itemId,
  double quantity,
  String workOrderId,
  String by,
});

/// What a finished job of each trade used, per job.
const Map<String, List<(String, double)>> _usedBy = {
  'electrical': [('inv-led-bulb', 4), ('inv-insulation-tape', 1)],
  'plumbing': [('inv-pvc-pipe', 1)],
  'structural': [('inv-white-paint', 1)],
  'airConditioning': [('inv-hvac-filter', 2)],
  'generalMaintenance': [('inv-white-paint', 1)],
};

/// The ledger behind today's stock (Objective 6.A): a consumption entry for
/// each history job's materials, and an opening delivery seven months ago,
/// chained so every entry's balance after is the next one's before and the
/// last is what the store holds now.
Future<void> _seedLedger(List<_Use> used) async {
  final names = {for (final item in _inventory) item.$1: item.$2};
  final balance = {for (final item in _inventory) item.$1: item.$5};
  final newestFirst = [...used]..sort((a, b) => b.at.compareTo(a.at));

  var n = 0;
  for (final use in newestFirst) {
    final after = balance[use.itemId]!;
    final before = after + use.quantity;
    balance[use.itemId] = before;
    n++;
    await _writeDoc(
      'inventory_transactions',
      'txn-h${n.toString().padLeft(3, '0')}',
      {
        'inventoryItemId': _str(use.itemId),
        'itemName': _str(names[use.itemId]!),
        'type': _str('consumption'),
        'quantity': _double(use.quantity),
        'quantityBefore': _double(before),
        'quantityAfter': _double(after),
        'workOrderId': _str(use.workOrderId),
        'accomplishmentReportId': _null(),
        'notes': _str('Deducted on accomplishment report submission'),
        'performedBy': _str(use.by),
        'performedByName': _str(_personnel[use.by]?.$1 ?? 'Technician'),
        'performedAt': _at(use.at),
      },
    );
  }

  final opened = DateTime.now().subtract(const Duration(days: 210));
  for (final (id, name, _, _, _, _, _, _) in _inventory) {
    await _writeDoc('inventory_transactions', 'txn-open-$id', {
      'inventoryItemId': _str(id),
      'itemName': _str(name),
      'type': _str('replenishment'),
      'quantity': _double(balance[id]!),
      'quantityBefore': _double(0),
      'quantityAfter': _double(balance[id]!),
      'workOrderId': _null(),
      'accomplishmentReportId': _null(),
      'notes': _str('Opening stock'),
      'performedBy': _str(adminUid),
      'performedByName': _str('Ramon Dela Cruz'),
      'performedAt': _at(opened),
    });
  }

  stdout.writeln(
    '  inventory_transactions: ${n + _inventory.length} '
    '($n used on history jobs, ${_inventory.length} opening deliveries)',
  );
}

/// Technicians' requests for materials, and what GSU pre-assigned
/// (Objective 6.B, Group 43): one waiting from each of two technicians, one
/// declined and one approved, its materials on wo-0013.
Future<void> _seedMaterialRequests() async {
  Map<String, Object?> lines(List<(String, double)> items) => {
    'arrayValue': {
      'values': [
        for (final (id, quantity) in items)
          _map({
            'inventoryItemId': _str(id),
            'itemName': _str(_inventory.firstWhere((i) => i.$1 == id).$2),
            'quantity': _double(quantity),
            'unitOfMeasurement': _str(
              _inventory.firstWhere((i) => i.$1 == id).$6,
            ),
          }),
      ],
    },
  };

  final requests = [
    (
      'rq-0001',
      'wo-0003',
      personnelUid,
      [('inv-led-bulb', 6.0)],
      'Two more fixtures in the reading area are failing.',
      'pending',
      null,
      2,
    ),
    (
      'rq-0002',
      'wo-0003',
      personnelUid,
      [('inv-romex-wire', 1.0)],
      'To rewire the study area fixtures.',
      'declined',
      'The fixtures share the existing circuit; no rewiring is approved. '
          'Replace the ballasts only.',
      20,
    ),
    (
      'rq-0003',
      'wo-0013',
      personnelUid,
      [('inv-socket-plate', 2.0), ('inv-insulation-tape', 1.0)],
      'The outlet plate is scorched; a spare in case the box needs one too.',
      'approved',
      'Collect them from Store Room A, Shelf B.',
      4,
    ),
    (
      'rq-0004',
      'wo-0002',
      personnelPlumberUid,
      [('inv-pvc-pipe', 2.0)],
      'The joint under the sink is cracked; the run needs replacing.',
      'pending',
      null,
      1,
    ),
  ];

  for (final (id, workOrderId, by, items, note, status, adminNote, hoursAgo)
      in requests) {
    final reviewed = status != 'pending';
    await _writeDoc('material_requests', id, {
      'workOrderId': _str(workOrderId),
      'requestedBy': _str(by),
      'requestedByName': _str(_personnel[by]!.$1),
      'items': lines(items),
      'status': _str(status),
      'note': _str(note),
      'adminNote': adminNote == null ? _null() : _str(adminNote),
      'reviewedBy': reviewed ? _str(adminUid) : _null(),
      'reviewedAt': reviewed ? _ago(Duration(hours: hoursAgo - 1)) : _null(),
      'createdAt': _ago(Duration(hours: hoursAgo)),
      'updatedAt': _ago(Duration(hours: reviewed ? hoursAgo - 1 : hoursAgo)),
    });
  }

  // rq-0003's materials, on the job it was approved for.
  for (final (itemId, quantity) in [
    ('inv-socket-plate', 2.0),
    ('inv-insulation-tape', 1.0),
  ]) {
    final item = _inventory.firstWhere((i) => i.$1 == itemId);
    await _writeDoc('work_orders/wo-0013/materials_allocated', itemId, {
      'itemName': _str(item.$2),
      'quantity': _double(quantity),
      'unitOfMeasurement': _str(item.$6),
      'allocatedBy': _str(adminUid),
      'allocatedAt': _ago(const Duration(hours: 3)),
    });
  }

  // Marcus is told of both answers, in the app's wording.
  final answers = [
    (
      'nt-rq-0002',
      PersonnelNotice.materialsDeclined(
        requestNumber: '#RQ-0002',
        workOrderTitle: 'Flickering Lights',
        adminNote:
            'The fixtures share the existing circuit; no rewiring is '
            'approved. Replace the ballasts only.',
      ),
      'wo-0003',
      19,
    ),
    (
      'nt-rq-0003',
      PersonnelNotice.materialsApproved(
        requestNumber: '#RQ-0003',
        workOrderTitle: 'Sparking Wall Outlet',
        adminNote: 'Collect them from Store Room A, Shelf B.',
      ),
      'wo-0013',
      3,
    ),
  ];
  for (final (id, notice, workOrderId, hoursAgo) in answers) {
    await _writeDoc('notifications', id, {
      'recipientId': _str(personnelUid),
      'type': _str(notice.type.id),
      'title': _str(notice.title),
      'body': _str(notice.body),
      'relatedEntityType': _str('work_orders'),
      'relatedEntityId': _str(workOrderId),
      'isRead': _bool(false),
      'readAt': _null(),
      'createdAt': _ago(Duration(hours: hoursAgo)),
    });
  }

  stdout.writeln(
    '  material_requests: ${requests.length} (2 waiting, 1 approved onto '
    'wo-0013, 1 declined)',
  );
}

/// A short audit trail, so the dashboard's Recent Activity panel and the
/// report detail view's history have something to show on a fresh
/// emulator. Entries the app writes itself look exactly like these.
/// The administrators' own notices (Objective 7.A), as the database's
/// triggers would have written them for the seeded data, so the console's
/// notification centre has something to show. Worded exactly as
/// supabase/migrations/*_admin_notifications.sql words them; both seeded
/// administrators get each one.
Future<void> _seedAdminNotices() async {
  // app.format_quantity: "12 units", "1 roll".
  String quantity(double value, String unit) {
    final amount = value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toString();
    final singular =
        value == 1 &&
        unit.length > 2 &&
        unit.endsWith('s') &&
        !unit.endsWith('ss');
    return '$amount ${singular ? unit.substring(0, unit.length - 1) : unit}';
  }

  _SeededReport report(String id) =>
      _seededReports.firstWhere((candidate) => candidate.id == id);
  String filed(String id) {
    final seeded = report(id);
    return '#${id.toUpperCase()} ${seeded.title} — ${seeded.facilityName}.';
  }

  final low = [
    for (final item in _inventory)
      if (item.$5 <= item.$7) item,
  ];
  final notices =
      <(String, NotificationType, String, String, String, String, int, bool)>[
        (
          'an-rep-0004',
          NotificationType.reportSubmitted,
          'New report submitted',
          filed('rep-0004'),
          'damage_reports',
          'rep-0004',
          report('rep-0004').submittedHoursAgo,
          false,
        ),
        (
          'an-rep-0001',
          NotificationType.reportSubmitted,
          'New urgent report submitted',
          filed('rep-0001'),
          'damage_reports',
          'rep-0001',
          report('rep-0001').submittedHoursAgo,
          true,
        ),
        (
          'an-wo-0009',
          NotificationType.reviewRequested,
          'Work ready for sign-off',
          'Rosa Villanueva submitted the accomplishment report for #WO-0009 '
              '(Loose Ceiling Panel). Sign it off or send it back.',
          'work_orders',
          'wo-0009',
          6,
          false,
        ),
        (
          'an-wo-0003',
          NotificationType.workStarted,
          'Work started',
          'Marcus Wright started working on #WO-0003 (Flickering Lights).',
          'work_orders',
          'wo-0003',
          44,
          true,
        ),
        (
          'an-rq-0001',
          NotificationType.materialsRequested,
          'Materials requested',
          'Marcus Wright asked for 1 material for #WO-0003.',
          'material_requests',
          'rq-0001',
          2,
          false,
        ),
        (
          'an-rq-0004',
          NotificationType.materialsRequested,
          'Materials requested',
          'Juan Luna asked for 1 material for #WO-0002.',
          'material_requests',
          'rq-0004',
          1,
          false,
        ),
        (
          'an-signup',
          NotificationType.accountRequested,
          'Account request',
          'Liza Mae Tan (liza.tan@dorsu.edu.ph) signed up and is waiting for '
              'approval.',
          'users',
          facultyPendingUid,
          20,
          false,
        ),
        // The materials seeded below their minimum.
        for (final (index, (id, name, _, _, onHand, unit, minimum, _))
            in low.indexed)
          (
            'an-low-$id',
            NotificationType.lowStockAlert,
            '${onHand <= 0 ? 'Out of stock' : 'Low stock'}: $name',
            '$name is down to ${quantity(onHand, unit)}; its minimum is '
                '${quantity(minimum, unit)}.',
            'inventory_items',
            id,
            const [8, 26, 30][index % 3],
            index > 0,
          ),
      ];

  for (final admin in [adminUid, secondAdminUid]) {
    for (final (id, type, title, body, entity, entityId, hoursAgo, isRead)
        in notices) {
      final created = DateTime.now().toUtc().subtract(
        Duration(hours: hoursAgo),
      );
      _notices++;
      await _writeDoc('notifications', '$id-$admin', {
        'recipientId': _str(admin),
        'type': _str(type.id),
        'title': _str(title),
        'body': _str(body),
        'relatedEntityType': _str(entity),
        'relatedEntityId': _str(entityId),
        'isRead': _bool(isRead),
        'readAt': isRead ? _at(created.add(const Duration(hours: 1))) : _null(),
        'createdAt': _at(created),
      });
    }
  }

  stdout.writeln(
    '  administrator notices: ${notices.length} for each of the two '
    'administrators (Objective 7.A)',
  );
}

Future<void> _seedAuditLogs() async {
  final entries = [
    (
      'aud-0001',
      'rep-0002',
      'damage_reports',
      'statusChanged',
      'Status changed from UNDER REVIEW to APPROVED',
      27,
    ),
    (
      'aud-0002',
      'rep-0002',
      'damage_reports',
      'assigned',
      'Assigned to Juan Luna',
      24,
    ),
    (
      'aud-0003',
      'wo-0002',
      'work_orders',
      'created',
      'Work order created from report rep-0002',
      24,
    ),
    (
      'aud-0004',
      'rep-0003',
      'damage_reports',
      'assigned',
      'Assigned to Marcus Wright',
      48,
    ),
    (
      'aud-0005',
      'wo-0003',
      'work_orders',
      'statusChanged',
      'Status changed from Pending to In Progress',
      44,
    ),
    (
      'aud-0006',
      'rep-0005',
      'damage_reports',
      'statusChanged',
      'Status changed from FOR REVIEW to COMPLETED',
      3,
    ),
  ];

  for (final (id, entityId, entityType, action, description, hoursAgo)
      in entries) {
    await _writeDoc('audit_logs', id, {
      'actorId': _str(adminUid),
      'actorName': _str('Ramon Dela Cruz'),
      'action': _str(action),
      'entityType': _str(entityType),
      'entityId': _str(entityId),
      'description': _str(description),
      'changes': _null(),
      'timestamp': _ago(Duration(hours: hoursAgo)),
    });
  }

  stdout.writeln('  audit_logs: ${entries.length}');
}

// --- where the seed goes ------------------------------------------------
//
// The data above is written through two sinks: [_writeDoc] collects each
// document (as the Firestore REST shape it was first written in), and
// [_createAuthUser] each sign-in account. `sql` renders the documents into
// supabase/seed.sql; `auth` creates the accounts in the Firebase Auth
// emulator.

final HttpClient _client = HttpClient();

/// Number of writes that failed, so the script can exit non-zero instead
/// of printing reassuring counts for data it never wrote.
int _failures = 0;

/// The Firebase emulators accept this bearer token as full administrative
/// access. No real credential is involved, and it only works against an
/// emulator: a live project rejects it outright.
const Map<String, String> _adminHeaders = {'Authorization': 'Bearer owner'};

/// The moment the seed is generated. Every time in it is written as an
/// offset from now() at that moment, so a database reset next month still
/// shows "2 hours ago" where the seed meant 2 hours ago.
final DateTime _anchor = DateTime.now().toUtc();

/// Every document, by path; a later write of the same path replaces it, as
/// a Firestore PATCH without a mask did.
final Map<String, ({String collection, String id, Map<String, Object?> fields})>
_docs = {};

/// The sign-in accounts: uid, email, password.
final List<({String uid, String email, String password})> _accounts = [];

Future<void> _writeDoc(
  String collection,
  String id,
  Map<String, Object?> fields,
) async {
  _docs['$collection/$id'] = (collection: collection, id: id, fields: fields);
}

Future<void> _createAuthUser({
  required String uid,
  required String email,
  required String password,
}) async {
  _accounts.add((uid: uid, email: email, password: password));
}

Future<bool> _authEmulatorReachable() async {
  try {
    final request = await _client
        .getUrl(Uri.parse('http://$authHost/'))
        .timeout(const Duration(seconds: 3));
    final response = await request.close().timeout(const Duration(seconds: 3));
    await response.drain<void>();
    return true;
  } on Object {
    return false;
  }
}

/// Creates each account in the Auth emulator with its fixed uid.
///
/// Uses the Admin-SDK-shaped endpoint rather than `accounts:signUp`: the
/// public sign-up endpoint assigns its own uid and rejects `localId`, but
/// the seeded `users` rows have to line up with real Auth uids or every
/// sign-in resolves to a missing profile. "Already exists" is fine: the
/// script stays re-runnable.
Future<void> _createAuthAccounts() async {
  for (final account in _accounts) {
    final uri = Uri.parse(
      'http://$authHost/identitytoolkit.googleapis.com/v1/'
      'projects/$projectId/accounts',
    );
    final request = await _client.postUrl(uri);
    request.headers.contentType = ContentType.json;
    _adminHeaders.forEach(request.headers.set);
    request.write(
      jsonEncode({
        'localId': account.uid,
        'email': account.email,
        'password': account.password,
        'emailVerified': true,
      }),
    );
    final response = await request.close();
    final body = await response.transform(utf8.decoder).join();
    final alreadyExists =
        body.contains('EMAIL_EXISTS') || body.contains('DUPLICATE_LOCAL_ID');
    if (response.statusCode >= 300 && !alreadyExists) {
      _failures++;
      stderr.writeln(
        '  ! auth ${account.email} -> ${response.statusCode} $body',
      );
    }
  }
}

// --- rendering the documents as SQL ---------------------------------------

/// Tables in the order their rows must go in: each after what it points
/// at. The ledger goes last, oldest entry first, because each entry moves
/// the stock (supabase/migrations/*_stock_ledger.sql).
const List<String> _tableOrder = [
  'users',
  'facilities',
  'assets',
  'app_config',
  'inventory_items',
  'tools',
  'work_orders',
  'damage_reports',
  'report_status_history',
  'tasks',
  'accomplishment_reports',
  'work_order_materials_used',
  'work_order_materials_allocated',
  'tool_loans',
  'material_requests',
  'feedback',
  'notifications',
  'audit_logs',
  'inventory_transactions',
];

/// Columns holding JSON: an array or map there is JSON, not a text array.
const Set<String> _jsonColumns = {'materials_used', 'items', 'changes', 'data'};

String _table(String collection) => switch (collection) {
  'config' => 'app_config',
  _ when collection.endsWith('/status_history') => 'report_status_history',
  _ when collection.endsWith('/materials_used') => 'work_order_materials_used',
  _ when collection.endsWith('/materials_allocated') =>
    'work_order_materials_allocated',
  _ => collection,
};

String _snake(String name) => name.replaceAllMapped(
  RegExp('[A-Z]'),
  (match) => '_${match[0]!.toLowerCase()}',
);

String _quote(String value) => "'${value.replaceAll("'", "''")}'";

/// A Firestore REST value as plain JSON, for jsonb columns.
Object? _plain(Map<String, Object?> value) {
  if (value.containsKey('stringValue')) return value['stringValue'];
  if (value.containsKey('integerValue')) {
    return int.parse(value['integerValue']! as String);
  }
  if (value.containsKey('doubleValue')) return value['doubleValue'];
  if (value.containsKey('booleanValue')) return value['booleanValue'];
  if (value.containsKey('nullValue')) return null;
  if (value.containsKey('timestampValue')) return value['timestampValue'];
  if (value['arrayValue'] case final Map<String, Object?> array) {
    final values = (array['values'] as List<Object?>?) ?? const [];
    return [for (final item in values) _plain(item! as Map<String, Object?>)];
  }
  if (value['mapValue'] case final Map<String, Object?> map) {
    final fields = (map['fields'] as Map<String, Object?>?) ?? const {};
    return {
      for (final MapEntry(:key, value: item) in fields.entries)
        key: _plain(item! as Map<String, Object?>),
    };
  }
  throw ArgumentError('Unknown value $value');
}

/// A time, as an offset from now() at reset.
String _time(String iso) {
  final offset = _anchor.difference(DateTime.parse(iso).toUtc());
  final ms = offset.inMilliseconds;
  return ms >= 0
      ? "now() - interval '$ms milliseconds'"
      : "now() + interval '${-ms} milliseconds'";
}

/// A Firestore REST value as a SQL literal for [column].
String _literal(String column, Map<String, Object?> value) {
  if (_jsonColumns.contains(column)) {
    return '${_quote(jsonEncode(_plain(value)))}::jsonb';
  }
  if (value.containsKey('stringValue')) {
    return _quote(value['stringValue']! as String);
  }
  if (value.containsKey('integerValue')) {
    return value['integerValue']! as String;
  }
  if (value.containsKey('doubleValue')) return '${value['doubleValue']}';
  if (value.containsKey('booleanValue')) return '${value['booleanValue']}';
  if (value.containsKey('nullValue')) return 'null';
  if (value.containsKey('timestampValue')) {
    return _time(value['timestampValue']! as String);
  }
  if (value['arrayValue'] case final Map<String, Object?> array) {
    final values = (array['values'] as List<Object?>?) ?? const [];
    if (values.isEmpty) return "'{}'::text[]";
    return 'array[${values.map((v) => _literal(column, v! as Map<String, Object?>)).join(', ')}]::text[]';
  }
  throw ArgumentError('No SQL for $column = $value');
}

/// One document's row: column → SQL literal.
Map<String, String> _row(
  String table,
  String collection,
  String id,
  Map<String, Object?> fields,
) {
  final row = <String, String>{};
  final parent = collection.contains('/') ? collection.split('/')[1] : null;
  switch (table) {
    case 'report_status_history':
      // Firestore ids were per report (h1, h2…); here they are global.
      row['id'] = _quote('$parent-$id');
      row['report_id'] = _quote(parent!);
    case 'work_order_materials_used' || 'work_order_materials_allocated':
      row['work_order_id'] = _quote(parent!);
      row['inventory_item_id'] = _quote(id);
    case 'app_config':
      row['id'] = _quote(id);
      final data = {
        for (final MapEntry(:key, :value) in fields.entries)
          if (key != 'updatedAt' && key != 'updatedBy')
            key: _plain(value! as Map<String, Object?>),
      };
      row['data'] = '${_quote(jsonEncode(data))}::jsonb';
      row['updated_by'] = _literal(
        'updated_by',
        fields['updatedBy']! as Map<String, Object?>,
      );
      row['updated_at'] = _literal(
        'updated_at',
        fields['updatedAt']! as Map<String, Object?>,
      );
      return row;
    default:
      row['id'] = _quote(id);
  }

  for (final MapEntry(:key, :value) in fields.entries) {
    final typed = value! as Map<String, Object?>;
    if (key == 'coordinates') {
      // A Firestore GeoPoint becomes two plain columns (no PostGIS).
      final point = typed['geoPointValue'] as Map<String, Object?>?;
      row['latitude'] = point == null ? 'null' : '${point['latitude']}';
      row['longitude'] = point == null ? 'null' : '${point['longitude']}';
      continue;
    }
    final column = _snake(key);
    row[column] = _literal(column, typed);
  }

  if (table == 'inventory_items') {
    // A material starts at zero; the ledger below brings it to its stock.
    row['quantity_available'] = '0';
  }
  return row;
}

String _renderSql() {
  final rows = <String, List<(String, Map<String, String>)>>{};
  for (final doc in _docs.values) {
    final table = _table(doc.collection);
    (rows[table] ??= []).add((
      doc.id,
      _row(table, doc.collection, doc.id, doc.fields),
    ));
  }
  for (final table in rows.keys) {
    if (!_tableOrder.contains(table)) {
      throw StateError('No place in the seed order for table $table');
    }
  }

  // A merged report points at the report it was merged into: parents first.
  rows['damage_reports']?.sort(
    (a, b) => (a.$2['duplicate_of'] == 'null' ? 0 : 1).compareTo(
      b.$2['duplicate_of'] == 'null' ? 0 : 1,
    ),
  );
  // The ledger, oldest first: each entry moves the stock from the last.
  int ageOf(Map<String, String> row) {
    final match = RegExp(r"([+-]) interval '(\d+) milliseconds'")
        .firstMatch(row['performed_at']!);
    if (match == null) return 0;
    final ms = int.parse(match[2]!);
    return match[1] == '-' ? ms : -ms;
  }

  rows['inventory_transactions']?.sort(
    (a, b) => ageOf(b.$2).compareTo(ageOf(a.$2)),
  );

  final out = StringBuffer()
    ..writeln('-- GSUhub demo data for the local Supabase stack.')
    ..writeln('--')
    ..writeln('-- GENERATED by `dart run tool/seed.dart sql`: edit the data in')
    ..writeln(
      '-- tool/seed.dart and regenerate, not this file. `supabase db reset`',
    )
    ..writeln(
      '-- applies it after the migrations. Times are offsets from now(), so',
    )
    ..writeln(
      '-- the demo always reads as recent. Never run against production.',
    )
    ..writeln('--')
    ..writeln(
      '-- Sign-in accounts are Firebase Auth emulator accounts with these',
    )
    ..writeln('-- same uids: `dart run tool/seed.dart auth`.')
    ..writeln()
    ..writeln('begin;')
    ..writeln()
    // Pedro Reyes is on leave now, with jobs he finished before it. The
    // rule that refuses work for someone on leave (20261219100000) is
    // about giving new work; the history only records old work, so the
    // rule is off while it goes in (2026-12-22: the reset failed on it).
    ..writeln('-- History from before Pedro Reyes went on leave: the rule')
    ..writeln('-- refusing new work for someone on leave is off meanwhile.')
    ..writeln(
      'alter table public.work_orders '
      'disable trigger work_orders_no_work_on_leave;',
    )
    ..writeln();
  for (final table in _tableOrder) {
    final list = rows[table];
    if (list == null || list.isEmpty) continue;
    out.writeln('-- $table: ${list.length}');
    for (final (_, row) in list) {
      final columns = row.keys.map((c) => '"$c"').join(', ');
      final values = row.values.join(', ');
      out.writeln('insert into public.$table ($columns) values ($values);');
    }
    out.writeln();
  }

  // The materials went in at zero and the ledger moved them; this stops the
  // reset if the entries no longer add up to the stock the demo shows.
  final designed = [
    for (final doc in _docs.values)
      if (doc.collection == 'inventory_items')
        "(${_quote(doc.id)}, ${_literal('quantity', doc.fields['quantityAvailable']! as Map<String, Object?>)})",
  ];
  if (designed.isNotEmpty) {
    out
      ..writeln('-- Every material at the stock the demo was written with.')
      ..writeln(r'do $$')
      ..writeln('declare')
      ..writeln('  wrong text;')
      ..writeln('begin')
      ..writeln(
        "  select string_agg(format('%s has %s, expected %s', "
        "i.id, i.quantity_available, d.quantity), '; ')",
      )
      ..writeln('    into wrong')
      ..writeln('    from (values')
      ..writeln('      ${designed.join(',\n      ')}')
      ..writeln('    ) d (id, quantity)')
      ..writeln('    left join public.inventory_items i using (id)')
      ..writeln('   where i.quantity_available is distinct from d.quantity;')
      ..writeln('  if wrong is not null then')
      ..writeln(
        "    raise exception 'The seed ledger does not add up: %', wrong;",
      )
      ..writeln('  end if;')
      ..writeln(r'end $$;')
      ..writeln();
  }
  out
    ..writeln(
      'alter table public.work_orders '
      'enable trigger work_orders_no_work_on_leave;',
    )
    ..writeln()
    ..writeln('commit;');
  return out.toString();
}

// Firestore REST value wrappers.
Map<String, Object?> _str(String value) => {'stringValue': value};
Map<String, Object?> _int(int value) => {'integerValue': '$value'};
Map<String, Object?> _double(double value) => {'doubleValue': value};
Map<String, Object?> _bool(bool value) => {'booleanValue': value};

/// An explicit null, which is not the same as omitting the field.
///
/// `where('x', isNull: true)` matches only documents that *have* the field
/// set to null; a document missing it entirely does not match. Seeded data
/// therefore has to write the same nulls `toFirestore()` writes, or queries
/// that filter on them silently return nothing.
Map<String, Object?> _null() => {'nullValue': null};

/// A timestamp [ago] before now, so seeded data has a believable spread
/// of ages — response time and the volume chart both measure elapsed time.
Map<String, Object?> _ago(Duration ago) => {
  'timestampValue': DateTime.now().toUtc().subtract(ago).toIso8601String(),
};

/// A timestamp at [moment] — for the history, whose dates are calendar
/// positions rather than distances from now.
Map<String, Object?> _at(DateTime moment) => {
  'timestampValue': moment.toUtc().toIso8601String(),
};

Map<String, Object?> _now() => {
  'timestampValue': DateTime.now().toUtc().toIso8601String(),
};
Map<String, Object?> _map(Map<String, Object?> fields) => {
  'mapValue': {'fields': fields},
};
Map<String, Object?> _strArray(List<String> values) => {
  'arrayValue': {'values': values.map(_str).toList(growable: false)},
};
Map<String, Object?> _intArray(List<int> values) => {
  'arrayValue': {'values': values.map(_int).toList(growable: false)},
};
