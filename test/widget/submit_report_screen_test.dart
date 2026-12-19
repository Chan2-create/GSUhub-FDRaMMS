import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/constants/damage_categories.dart';
import 'package:gsuhub/core/di/repository_providers.dart';
import 'package:gsuhub/core/di/service_providers.dart';
import 'package:gsuhub/core/enums/priority_level.dart';
import 'package:gsuhub/core/enums/user_role.dart';
import 'package:gsuhub/core/errors/failures.dart';
import 'package:gsuhub/core/services/auth_service.dart';
import 'package:gsuhub/core/services/location_service.dart';
import 'package:gsuhub/core/services/photo_picker_service.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/features/damage_reports/presentation/submission/submit_report_screen.dart';
import 'package:gsuhub/features/damage_reports/presentation/submission/widgets/camera_step.dart';
import 'package:gsuhub/features/damage_reports/presentation/submission/widgets/common_problem_chips.dart';
import 'package:gsuhub/features/damage_reports/presentation/submission/widgets/location_card.dart';
import 'package:gsuhub/features/map_view/presentation/widgets/geo_tag_map.dart';
import 'package:gsuhub/features/qr_codes/presentation/qr_scanner_screen.dart';
import 'package:intl/intl.dart';

import '../support/fake_admin_backend.dart';
import '../support/fake_config_repository.dart';
import '../support/fake_holidays.dart';
import '../support/fake_report_form_backend.dart';

/// The Report Damage screen (Figma `165:137`, Objective 3.C), end to end
/// against scripted camera, GPS, Storage and Firestore. Three steps since
/// 2026-12-08: the camera, the details, then the place and Submit.
void main() {
  const requestor = AuthUser(
    uid: 'faculty-1',
    email: 'faculty@dorsu.edu.ph',
    role: UserRole.requestor,
  );

  late FakePhotoPicker picker;
  late FakeCameraService camera;
  late FakeLocationService location;
  late FakeStorageService storage;
  late FakeSubmittingReportRepository reports;
  late FakeFacilityRepository facilities;
  GeoCoordinates? pinnedPoint;

  /// What the QR reader reads, in the camera step and on the Location
  /// step's full-screen scanner.
  String? scannedCode;

  /// Whether the fake reader's camera has a torch.
  bool readerHasTorch = true;

  setUp(() {
    scannedCode = null;
    readerHasTorch = true;
    picker = FakePhotoPicker();
    camera = FakeCameraService();
    location = FakeLocationService();
    storage = FakeStorageService();
    reports = FakeSubmittingReportRepository();
    facilities = FakeFacilityRepository();
    pinnedPoint = null;
  });

  Future<void> pumpScreen(WidgetTester tester) async {
    // A phone, as the design is drawn.
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authServiceProvider.overrideWithValue(
            FakeAuthService(user: requestor),
          ),
          userRepositoryProvider.overrideWithValue(
            FakeUserRepository(
              personnel: const Result.success([]),
              signedIn: requestor,
            ),
          ),
          photoPickerServiceProvider.overrideWithValue(picker),
          cameraServiceProvider.overrideWithValue(camera),
          locationServiceProvider.overrideWithValue(location),
          storageServiceProvider.overrideWithValue(storage),
          damageReportRepositoryProvider.overrideWithValue(reports),
          facilityRepositoryProvider.overrideWithValue(facilities),
          configRepositoryProvider.overrideWithValue(FakeConfigRepository()),
          holidayRepositoryProvider.overrideWithValue(FakeHolidayRepository()),
          // No network in tests: an empty tile layer, and a scanner and
          // pin picker that answer at once.
          mapTileLayerProvider.overrideWithValue(const SizedBox.shrink()),
          mapPinLauncherProvider.overrideWithValue(
            (_, start) async => pinnedPoint,
          ),
          qrScanViewProvider.overrideWithValue(
            ({required onCode, required torchOn, required onHasTorch}) =>
                _FakeReader(
                  onCode: () => onCode(scannedCode!),
                  torchOn: torchOn,
                  onHasTorch: onHasTorch,
                  hasTorch: readerHasTorch,
                ),
          ),
          qrScanLauncherProvider.overrideWithValue((_) async => scannedCode),
        ],
        child: const MaterialApp(home: SubmitReportScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  /// Opens the select showing [current] and picks [choice].
  Future<void> choose(
    WidgetTester tester,
    String current,
    String choice,
  ) async {
    await tapVisible(tester, find.text(current));
    await tester.tap(find.text(choice).last);
    await tester.pumpAndSettle();
  }

  final shutter = find.byKey(CameraStep.shutterKey);
  final gallery = find.byKey(CameraStep.galleryKey);
  final check = find.byKey(CameraStep.nextKey);
  final next = find.widgetWithText(FilledButton, 'Next');

  Future<void> takePhoto(WidgetTester tester) async {
    await tester.tap(shutter);
    await tester.pumpAndSettle();
  }

  /// A photo, then the check: on to the details.
  Future<void> toDetails(WidgetTester tester) async {
    await takePhoto(tester);
    await tester.tap(check);
    await tester.pumpAndSettle();
  }

  Future<void> fillDetails(WidgetTester tester) async {
    await tester.enterText(
      find.widgetWithText(TextField, 'e.g., Broken Ceiling Fan'),
      'Cracked window pane',
    );
    await choose(tester, 'Select Level', 'High');
    await choose(tester, 'Select Type', 'Carpentry');
    await tester.enterText(
      find.widgetWithText(
        TextField,
        "e.g., The ceiling fan won't turn on and smells like burning.",
      ),
      'The pane beside the door is cracked across.',
    );
  }

  /// Through the photo and the details to the place.
  Future<void> toPlace(WidgetTester tester) async {
    await toDetails(tester);
    await fillDetails(tester);
    await tapVisible(tester, next);
  }

  Future<void> fillIn(WidgetTester tester) async {
    await toPlace(tester);
    await choose(tester, 'Select Building', 'Engineering Building');
    await choose(tester, 'Select Room', 'Room 203');
  }

  group('the camera step', () {
    testWidgets('opens first: the shutter, the gallery, and no check until '
        'there is a photo', (tester) async {
      await pumpScreen(tester);

      expect(find.text('Step 1 of 3'), findsOneWidget);
      expect(shutter, findsOneWidget);
      expect(gallery, findsOneWidget);
      expect(check, findsNothing);
      expect(camera.openSessions, 1);
    });

    testWidgets('a photo taken shows above the buttons, and the check '
        'appears', (tester) async {
      await pumpScreen(tester);

      await takePhoto(tester);

      expect(camera.shots, 1);
      expect(find.byTooltip('Remove photo 1'), findsOneWidget);
      expect(check, findsOneWidget);
      expect(find.textContaining('1 of 5 photos'), findsOneWidget);
    });

    testWidgets('the gallery adds photos too', (tester) async {
      await pumpScreen(tester);

      await tester.tap(gallery);
      await tester.pumpAndSettle();

      expect(picker.requests.single.source, PhotoSource.gallery);
      expect(picker.requests.single.limit, 5);
      expect(check, findsOneWidget);
    });

    testWidgets('a photo can be removed', (tester) async {
      await pumpScreen(tester);
      await takePhoto(tester);

      await tester.tap(find.byTooltip('Remove photo 1'));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Remove photo 1'), findsNothing);
      expect(check, findsNothing);
    });

    testWidgets('five is the most: then the shutter takes no more', (
      tester,
    ) async {
      await pumpScreen(tester);
      for (var i = 0; i < 5; i++) {
        await takePhoto(tester);
      }
      expect(find.textContaining('5 of 5 photos'), findsOneWidget);

      await tester.tap(shutter, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(camera.shots, 5);
    });

    testWidgets('the light switches on and off', (tester) async {
      await pumpScreen(tester);

      await tester.tap(find.byTooltip('Turn the light on'));
      await tester.pumpAndSettle();
      expect(camera.light, isTrue);

      await tester.tap(find.byTooltip('Turn the light off'));
      await tester.pumpAndSettle();
      expect(camera.light, isFalse);
    });

    testWidgets('with the camera refused, it says how to allow it, and the '
        'gallery still works', (tester) async {
      camera.failure = const PermissionFailure('Camera access is blocked.');
      await pumpScreen(tester);

      expect(find.text('Camera access is blocked.'), findsOneWidget);
      expect(find.text('Allow camera'), findsOneWidget);
      await tester.tap(find.text('Open settings'));
      await tester.pumpAndSettle();
      expect(camera.settingsOpened, 1);

      // Allowed now: asked again, it opens.
      camera.failure = null;
      await tester.tap(find.text('Allow camera'));
      await tester.pumpAndSettle();
      expect(camera.openSessions, 1);
      expect(find.text('Allow camera'), findsNothing);
    });

    testWidgets('with no camera at all, the gallery carries the report on', (
      tester,
    ) async {
      camera.failure = const ValidationFailure('No camera is available.');
      await pumpScreen(tester);

      expect(find.text('Try again'), findsOneWidget);
      expect(find.text('Open settings'), findsNothing);
      await tester.tap(gallery);
      await tester.pumpAndSettle();
      await tester.tap(check);
      await tester.pumpAndSettle();
      expect(find.text('Step 2 of 3 · Problem'), findsOneWidget);
    });

    testWidgets('the camera closes when the step is left and opens again on '
        'return', (tester) async {
      await pumpScreen(tester);
      await toDetails(tester);
      expect(camera.openSessions, 0);

      await tester.tap(find.text('Change'));
      await tester.pumpAndSettle();
      expect(camera.openSessions, 1);
      // The photo is still there.
      expect(find.byTooltip('Remove photo 1'), findsOneWidget);
    });

    testWidgets('and while the app is in the background', (tester) async {
      await pumpScreen(tester);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      // The spinner shows until it is back, so a frame, not a settle.
      await tester.pump();
      expect(camera.openSessions, 0);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(camera.openSessions, 1);
    });
  });

  group('Scan room QR (2026-12-10)', () {
    final scanMode = find.byKey(CameraStep.scanModeKey);
    final reader = find.byKey(const ValueKey('fake-reader'));
    final status = find.byKey(CameraStep.scanStatusKey);

    Future<void> readCode(WidgetTester tester, String code) async {
      scannedCode = code;
      await tester.tap(scanMode);
      await tester.pumpAndSettle();
      await tester.tap(reader);
      await tester.pumpAndSettle();
    }

    testWidgets('the switch closes the photo camera and opens the reader', (
      tester,
    ) async {
      await pumpScreen(tester);
      expect(find.text('Photo'), findsOneWidget);
      expect(find.text('Scan room QR'), findsOneWidget);

      await tester.tap(scanMode);
      await tester.pumpAndSettle();

      expect(camera.openSessions, 0);
      expect(reader, findsOneWidget);
      expect(shutter, findsNothing);
      expect(find.text("Scan the room's QR code"), findsOneWidget);
      expect(find.textContaining('GSUhub QR sticker'), findsOneWidget);

      await tester.tap(find.byKey(CameraStep.photoModeKey));
      await tester.pumpAndSettle();
      expect(camera.openSessions, 1);
      expect(shutter, findsOneWidget);
    });

    testWidgets("a room's code shows the room with a check, turns back to "
        'Photo, and fills in the Location step', (tester) async {
      await pumpScreen(tester);
      await readCode(tester, 'FAC-FAC-ENG-203');

      expect(
        find.descendant(
          of: status,
          matching: find.text('Room 203 · Engineering Building'),
        ),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);

      await tester.pump(CameraStep.foundPause);
      await tester.pumpAndSettle();
      expect(shutter, findsOneWidget);
      expect(camera.openSessions, 1);
      expect(
        find.descendant(
          of: find.byKey(CameraStep.scannedPlaceKey),
          matching: find.text('Room 203 · Engineering Building'),
        ),
        findsOneWidget,
      );

      await toPlace(tester);
      expect(find.text('Engineering Building'), findsWidgets);
      expect(find.textContaining('Room 203'), findsOneWidget);
      expect(find.byKey(LocationCard.fromScanKey), findsOneWidget);
    });

    testWidgets('an unregistered code says so, stays on the reader and fills '
        'in nothing', (tester) async {
      await pumpScreen(tester);
      await readCode(tester, 'SOMETHING-ELSE');

      expect(
        find.descendant(
          of: status,
          matching: find.textContaining("isn't registered"),
        ),
        findsOneWidget,
      );
      await tester.pump(CameraStep.foundPause);
      await tester.pumpAndSettle();
      expect(reader, findsOneWidget);

      await tester.tap(find.byKey(CameraStep.photoModeKey));
      await tester.pumpAndSettle();
      expect(find.byKey(CameraStep.scannedPlaceKey), findsNothing);
      await toPlace(tester);
      expect(find.text('Select Building'), findsOneWidget);
      expect(find.byKey(LocationCard.fromScanKey), findsNothing);
    });

    testWidgets('choosing another room takes the From QR scan mark away', (
      tester,
    ) async {
      await pumpScreen(tester);
      await readCode(tester, 'FAC-FAC-ENG-203');
      await tester.pump(CameraStep.foundPause);
      await tester.pumpAndSettle();
      await toPlace(tester);
      expect(find.byKey(LocationCard.fromScanKey), findsOneWidget);

      await choose(tester, 'Engineering Building', 'Main Library');

      expect(find.byKey(LocationCard.fromScanKey), findsNothing);
    });

    testWidgets('the torch switches on and off in scan mode, and is off '
        'again next time', (tester) async {
      await pumpScreen(tester);
      await tester.tap(scanMode);
      await tester.pumpAndSettle();
      expect(find.text('torch off'), findsOneWidget);

      await tester.tap(find.byTooltip('Turn the light on'));
      await tester.pumpAndSettle();
      expect(find.text('torch on'), findsOneWidget);

      await tester.tap(find.byTooltip('Turn the light off'));
      await tester.pumpAndSettle();
      expect(find.text('torch off'), findsOneWidget);

      await tester.tap(find.byTooltip('Turn the light on'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(CameraStep.photoModeKey));
      await tester.pumpAndSettle();
      await tester.tap(scanMode);
      await tester.pumpAndSettle();
      expect(find.text('torch off'), findsOneWidget);
    });

    testWidgets('with no torch on the camera, no torch button', (tester) async {
      readerHasTorch = false;
      await pumpScreen(tester);
      await tester.tap(scanMode);
      await tester.pumpAndSettle();

      expect(find.byTooltip('Turn the light on'), findsNothing);
    });

    testWidgets('Scan room QR on the Location step fills it in too', (
      tester,
    ) async {
      scannedCode = 'FAC-FAC-ENG-203';
      await pumpScreen(tester);
      await toPlace(tester);
      expect(find.byKey(LocationCard.fromScanKey), findsNothing);

      await tapVisible(tester, find.byKey(LocationCard.scanKey));

      expect(
        find.text(
          'Filled in from the QR code: Room 203, Engineering Building.',
        ),
        findsOneWidget,
      );
      expect(find.byKey(LocationCard.fromScanKey), findsOneWidget);
    });
  });

  testWidgets('Back steps back, keeping what was entered', (tester) async {
    await pumpScreen(tester);
    await toPlace(tester);
    expect(find.text('Step 3 of 3 · Classroom / Office'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Step 2 of 3 · Problem'), findsOneWidget);
    expect(find.text('Cracked window pane'), findsOneWidget);

    // The phone's own Back too.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(shutter, findsOneWidget);
    expect(find.byTooltip('Remove photo 1'), findsOneWidget);
  });

  testWidgets("shows the design's sections and labels, a step at a time", (
    tester,
  ) async {
    await pumpScreen(tester);
    await toDetails(tester);

    for (final text in [
      'Report Damage',
      'Step 2 of 3 · Problem',
      'PHOTOS (1)',
      // Laid out like the top of the Work Order Form (2026-12-13).
      'WORK ORDER REQUEST',
      'Requested by',
      'Ramon Dela Cruz',
      'Date requested',
      DateFormat('EEE, MMM d, y').format(DateTime.now()),
      'PROBLEM',
      'In a few words: tap one, or type your own.',
      "What's wrong? Say what you see and since when.",
      'DATE NEEDED (OPTIONAL)',
      'Helps GSU sort it',
      'DAMAGE TYPE',
      'URGENCY LEVEL',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.text('FACILITY / ISSUE TITLE'), findsNothing);
    // The rest of the form, in plain words, under Next.
    expect(
      find.text(
        'After you submit: GSU assigns it → Utility fixes it → GSU inspects '
        'it → you confirm and rate it',
      ),
      findsOneWidget,
    );
    // The paper's order: the request, the problem, the date needed, then
    // what the paper does not ask.
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('WORK ORDER REQUEST'), lessThan(top('PROBLEM')));
    expect(top('PROBLEM'), lessThan(top('DATE NEEDED (OPTIONAL)')));
    expect(top('DATE NEEDED (OPTIONAL)'), lessThan(top('Helps GSU sort it')));
    expect(top('Helps GSU sort it'), lessThan(top('DAMAGE TYPE')));
    expect(find.text('Select Type'), findsOneWidget);
    expect(find.text('BUILDING'), findsNothing);
    expect(find.byTooltip('Scan a facility QR code'), findsNothing);

    await fillDetails(tester);
    await tapVisible(tester, next);
    for (final text in [
      'Step 3 of 3 · Classroom / Office',
      'BUILDING',
      'ROOM',
      'GPS LOCATION',
      'AUTO-CAPTURE',
      'Submit Report',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    // No QR scan since 2026-12-09: the rooms' stickers went.
    expect(find.byTooltip('Scan a facility QR code'), findsNothing);
    expect(find.text('PROBLEM'), findsNothing);
  });

  testWidgets('Next on empty details marks what is missing and stays', (
    tester,
  ) async {
    await pumpScreen(tester);
    await toDetails(tester);

    await tapVisible(tester, next);

    for (final message in [
      'Say the problem in a few words.',
      'Choose how urgent this is.',
      'Describe the problem.',
    ]) {
      expect(find.text(message), findsOneWidget, reason: message);
    }
    expect(find.text('Step 2 of 3 · Problem'), findsOneWidget);
  });

  testWidgets('a common problem is tapped in, and a title that says '
      'nothing is asked again', (tester) async {
    await pumpScreen(tester);
    await toDetails(tester);
    final title = find.widgetWithText(TextField, 'e.g., Broken Ceiling Fan');
    String titleText() => tester
        .widget<TextField>(
          find.byWidgetPredicate(
            (w) =>
                w is TextField &&
                w.decoration?.hintText == 'e.g., Broken Ceiling Fan',
          ),
        )
        .controller!
        .text;
    final pipe = find.byKey(CommonProblemChips.chipKey('Leaking pipe'));

    // "Hh" was filed on the live system; GSU could not tell what from it.
    await tester.enterText(title, 'Hh');
    await tapVisible(tester, next);
    const ask = 'Say what is broken, like “Leaking pipe”.';
    expect(find.text(ask), findsOneWidget);
    expect(find.text('Step 2 of 3 · Problem'), findsOneWidget);

    await tapVisible(tester, pipe);
    expect(titleText(), 'Leaking pipe');
    expect(tester.widget<ChoiceChip>(pipe).selected, isTrue);
    expect(find.text(ask), findsNothing);

    // Another press takes it out.
    await tapVisible(tester, pipe);
    expect(titleText(), isEmpty);
    expect(tester.widget<ChoiceChip>(pipe).selected, isFalse);
  });

  testWidgets('Submit with no place marks it, and sends nothing', (
    tester,
  ) async {
    await pumpScreen(tester);
    await toPlace(tester);
    // Not marked before it was tried.
    expect(find.text('Choose the building.'), findsNothing);

    await tapVisible(tester, find.text('Submit Report'));

    expect(find.text('Choose the building.'), findsOneWidget);
    expect(storage.uploadedPaths, isEmpty);
    expect(reports.submissions, isEmpty);
  });

  testWidgets('a completed form uploads, files, confirms and starts over', (
    tester,
  ) async {
    await pumpScreen(tester);
    await fillIn(tester);

    await tapVisible(tester, find.text('Submit Report'));

    expect(find.text('Report submitted'), findsOneWidget);
    // The number the database gave it, as Feed names it (2026-12-19), not
    // the first letters of its id.
    expect(
      find.text(
        'Report #DR-2026-0047 has been sent to the General Services Unit '
        'for review.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('#DR-AUTORE'), findsNothing);
    final filed = reports.submissions.single.submission;
    expect(filed.title, 'Cracked window pane');
    expect(filed.requestorPriority, PriorityLevel.high);
    expect(filed.requestorCategory, DamageCategory.carpentry);
    expect(filed.facilityId, 'fac-eng-203');
    expect(filed.photoUrls, hasLength(1));
    expect(filed.coordinates, isNull, reason: 'the geo-tag was left off');
    expect(filed.dateNeeded, isNull, reason: 'the date needed is optional');

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    // A fresh report, from the camera.
    expect(shutter, findsOneWidget);
    expect(check, findsNothing);
    await toDetails(tester);
    expect(find.text('Cracked window pane'), findsNothing);
  });

  testWidgets('a report not read back is confirmed without a number', (
    tester,
  ) async {
    reports.refNo = null;
    await pumpScreen(tester);
    await fillIn(tester);

    await tapVisible(tester, find.text('Submit Report'));

    expect(find.text('Report submitted'), findsOneWidget);
    expect(find.textContaining('You can follow it in Feed.'), findsOneWidget);
    expect(find.textContaining('#DR-'), findsNothing);
    expect(reports.submissions, hasLength(1));
  });

  testWidgets('the date needed, when chosen, goes with the report', (
    tester,
  ) async {
    await pumpScreen(tester);
    await toDetails(tester);
    await fillDetails(tester);

    expect(find.text('DATE NEEDED (OPTIONAL)'), findsOneWidget);
    await tapVisible(tester, find.text('Choose a date'));
    // The first working day the picker offers.
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('Choose a date'), findsNothing);
    expect(find.byTooltip('Clear the date needed'), findsOneWidget);

    await tapVisible(tester, next);
    await choose(tester, 'Select Building', 'Engineering Building');
    await choose(tester, 'Select Room', 'Room 203');
    await tapVisible(tester, find.text('Submit Report'));

    final needed = reports.submissions.single.submission.dateNeeded;
    expect(needed, isNotNull);
    expect(needed!.weekday, lessThanOrEqualTo(DateTime.friday));
    expect(
      DateUtils.dateOnly(needed).isBefore(DateUtils.dateOnly(DateTime.now())),
      isFalse,
    );
  });

  testWidgets('auto-capture attaches the position and shows it on the map', (
    tester,
  ) async {
    await pumpScreen(tester);
    await toPlace(tester);
    await choose(tester, 'Select Building', 'Engineering Building');

    await tapVisible(tester, find.text('AUTO-CAPTURE'));

    expect(find.byType(GeoTagMapPreview), findsOneWidget);
    expect(find.text('Engineering Building, DOrSU'), findsOneWidget);
    expect(find.text('Lat: 7.2048, Long: 126.5354'), findsOneWidget);
    expect(find.text('Tap to adjust location on map'), findsOneWidget);
  });

  testWidgets('the pin picker moves the geo-tag', (tester) async {
    pinnedPoint = const GeoCoordinates(latitude: 7.2051, longitude: 126.5360);
    await pumpScreen(tester);
    await toPlace(tester);
    await tapVisible(tester, find.text('AUTO-CAPTURE'));

    await tapVisible(tester, find.text('Tap to adjust location on map'));

    expect(find.text('Lat: 7.2051, Long: 126.5360'), findsOneWidget);
  });

  testWidgets('the urgency and the geo-tag are saved exactly as chosen '
      '(2026-12-08, with the campus outline on the map)', (tester) async {
    // A pin placed on the campus, at six decimals.
    pinnedPoint = const GeoCoordinates(
      latitude: 6.932123,
      longitude: 126.255291,
    );
    await pumpScreen(tester);
    await fillIn(tester);
    await tapVisible(tester, find.text('AUTO-CAPTURE'));
    await tapVisible(tester, find.text('Tap to adjust location on map'));

    await tapVisible(tester, find.text('Submit Report'));

    final filed = reports.submissions.single.submission;
    expect(filed.requestorPriority, PriorityLevel.high);
    expect(filed.coordinates, isNotNull);
    expect(filed.coordinates!.latitude, 6.932123);
    expect(filed.coordinates!.longitude, 126.255291);
  });

  testWidgets('a geo-tag off the campus is not refused', (tester) async {
    // FakeLocationService answers with a point well off the DOrSU campus.
    await pumpScreen(tester);
    await fillIn(tester);
    await tapVisible(tester, find.text('AUTO-CAPTURE'));

    await tapVisible(tester, find.text('Submit Report'));

    final filed = reports.submissions.single.submission;
    expect(filed.coordinates!.latitude, 7.2048);
    expect(filed.coordinates!.longitude, 126.5354);
  });

  testWidgets('the geo-tag pin looks the same for every urgency level', (
    tester,
  ) async {
    await pumpScreen(tester);
    await toPlace(tester);
    await tapVisible(tester, find.text('AUTO-CAPTURE'));

    Finder pinOf() => find.descendant(
      of: find.byType(GeoTagMapPreview),
      matching: find.byWidgetPredicate(
        (widget) => widget is SvgPicture,
        description: 'the geo-tag pin',
      ),
    );
    String drawn() {
      final pin = tester.widget<SvgPicture>(pinOf());
      return '${pin.bytesLoader} ${pin.colorFilter} ${pin.width}x${pin.height}';
    }

    // The urgency is on the details step, a step back.
    final looks = <String>{drawn()};
    var current = 'High';
    for (final level in PriorityLevel.values) {
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await choose(tester, current, level.title);
      current = level.title;
      await tapVisible(tester, next);
      looks.add(drawn());
    }
    expect(looks, hasLength(1));
    expect(tester.widget<SvgPicture>(pinOf()).colorFilter, isNull);
  });

  testWidgets('a refused location explains itself and offers a retry', (
    tester,
  ) async {
    location.result = const Result.failure(
      PermissionFailure('Location access was not allowed.'),
    );
    await pumpScreen(tester);
    await toPlace(tester);

    await tapVisible(tester, find.text('AUTO-CAPTURE'));

    expect(find.text('Location access was not allowed.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.byType(GeoTagMapPreview), findsNothing);
  });

  testWidgets('buildings that fail to load say so, with a retry', (
    tester,
  ) async {
    facilities = FakeFacilityRepository(
      failure: const NetworkFailure('The request timed out.'),
    );
    await pumpScreen(tester);
    await toPlace(tester);

    expect(find.text('The request timed out.'), findsOneWidget);
    expect(find.text('Unavailable'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  // The Building and Room selects (2026-11-13): a select that cannot open
  // says why when it is pressed. On the live system the only room had
  // been deleted, and two greyed boxes that ignored every press read as
  // broken.
  group('building and room', () {
    testWidgets('with no room registered, the form says so and each select '
        'explains itself', (tester) async {
      facilities = FakeFacilityRepository(facilities: const []);
      await pumpScreen(tester);
      await toPlace(tester);

      const none =
          'No buildings or rooms are registered yet, so a report cannot be '
          'filed. Please ask the GSU office to add them.';
      expect(find.text('None registered'), findsOneWidget);
      expect(find.text(none), findsOneWidget);
      expect(find.text('Check again'), findsOneWidget);

      await tapVisible(tester, find.text('None registered'));
      expect(find.widgetWithText(SnackBar, none), findsOneWidget);

      await tapVisible(tester, find.text('Select Room'));
      expect(find.widgetWithText(SnackBar, none), findsOneWidget);
    });

    testWidgets('Room asks for the building first, then lists that '
        "building's rooms only", (tester) async {
      await pumpScreen(tester);
      await toPlace(tester);

      await tapVisible(tester, find.text('Select Room'));
      expect(
        find.widgetWithText(SnackBar, 'Choose the building first.'),
        findsOneWidget,
      );
      // Nothing opened.
      expect(find.text('Room 101'), findsNothing);

      await choose(tester, 'Select Building', 'Engineering Building');
      await tapVisible(tester, find.text('Select Room'));
      expect(find.text('Room 101'), findsOneWidget);
      expect(find.text('Room 203'), findsOneWidget);
      expect(find.text('Level 2'), findsNothing, reason: 'the library');
      await tester.tap(find.text('Room 203').last);
      await tester.pumpAndSettle();
      expect(find.text('Room 203'), findsOneWidget);

      // Another building: its own room, and the old choice is dropped.
      await choose(tester, 'Engineering Building', 'Main Library');
      expect(find.text('Room 203'), findsNothing);
      await tapVisible(tester, find.text('Select Room'));
      expect(find.text('Level 2'), findsOneWidget);
      expect(find.text('Room 101'), findsNothing);
    });
  });

  testWidgets('a failed filing is shown and can be retried', (tester) async {
    reports.submitResult = const Result.failure(
      NetworkFailure('The request timed out.'),
    );
    await pumpScreen(tester);
    await fillIn(tester);

    await tapVisible(tester, find.text('Submit Report'));
    expect(find.text('The request timed out.'), findsOneWidget);
    expect(find.text('Report submitted'), findsNothing);

    reports.submitResult = const Result.success(null);
    await tapVisible(tester, find.text('Submit Report'));

    expect(find.text('Report submitted'), findsOneWidget);
    expect(storage.uploadedPaths, hasLength(1), reason: 'not sent twice');
  });
}

/// Stands in for the camera step's QR reader: a button that reads the
/// code, and a line saying whether the torch is on.
class _FakeReader extends StatefulWidget {
  const _FakeReader({
    required this.onCode,
    required this.torchOn,
    required this.onHasTorch,
    required this.hasTorch,
  });

  final VoidCallback onCode;
  final bool torchOn;
  final ValueChanged<bool> onHasTorch;
  final bool hasTorch;

  @override
  State<_FakeReader> createState() => _FakeReaderState();
}

class _FakeReaderState extends State<_FakeReader> {
  @override
  void initState() {
    super.initState();
    // As the real reader does once its camera has started.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => widget.onHasTorch(widget.hasTorch),
    );
  }

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextButton(
          key: const ValueKey('fake-reader'),
          onPressed: widget.onCode,
          child: const Text('Read the code'),
        ),
        Text(widget.torchOn ? 'torch on' : 'torch off'),
      ],
    ),
  );
}
