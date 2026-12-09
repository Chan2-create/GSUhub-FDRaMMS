import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/constants/app_colors.dart';
import '../../../../../core/constants/app_spacing.dart';
import '../../../../../core/di/service_providers.dart';
import '../../../../../core/errors/failures.dart';
import '../../../../../core/services/camera_service.dart';
import '../../../../../core/services/photo_picker_service.dart';
import '../../../../../core/utils/result.dart';
import '../../../../qr_codes/presentation/qr_scanner_screen.dart';
import '../report_form_controller.dart';
import '../report_form_state.dart';

/// The report's first step (2026-12-08, after GCash's QR reader): the
/// live camera, with the gallery on the left of the shutter and Next on
/// the right once there is a photo.
///
/// Several photos can be taken in a row, up to the report's five; each
/// shows above the buttons with a badge to remove it. With no camera — a
/// refusal, a browser without one — the gallery still works, and the
/// step says how to allow the camera.
///
/// The camera is closed when the step is left and while the app is in
/// the background (the gallery itself sends it there), and opened again
/// on return.
///
/// **Scan room QR (2026-12-10; manuscript §3.4, "Scan QR codes to auto-fill
/// facility or asset information during report submission"):** a Photo |
/// Scan room QR switch at the top turns the same screen into a QR reader.
/// The photo camera is closed first, since a phone opens one camera at a
/// time. A room's code fills in the Location step; the step says which room
/// with a check, then turns back to Photo by itself. Scanning is optional:
/// the building and room can still be chosen by hand.
class CameraStep extends ConsumerStatefulWidget {
  const CameraStep({
    required this.photos,
    required this.enabled,
    required this.onTaken,
    required this.onGallery,
    required this.onRemove,
    required this.onNext,
    required this.onClose,
    this.onScanCode,
    this.scannedPlace,
    super.key,
  });

  final List<DraftPhoto> photos;
  final bool enabled;

  /// A photo the camera took, to attach.
  final ValueChanged<PickedPhoto> onTaken;
  final VoidCallback onGallery;
  final ValueChanged<int> onRemove;
  final VoidCallback onNext;
  final VoidCallback onClose;

  /// Takes a scanned code: the room it named ("Room 204 · CAS Building"),
  /// or why it was not taken. Null leaves the scan switch out.
  final Future<Result<String>> Function(String code)? onScanCode;

  /// The room a scan chose, shown while taking photos; null for none.
  final String? scannedPlace;

  static const Key shutterKey = ValueKey('report-camera-shutter');
  static const Key galleryKey = ValueKey('report-camera-gallery');
  static const Key nextKey = ValueKey('report-camera-next');
  static const Key photoModeKey = ValueKey('report-camera-mode-photo');
  static const Key scanModeKey = ValueKey('report-camera-mode-scan');
  static const Key scanStatusKey = ValueKey('report-camera-scan-status');
  static const Key scannedPlaceKey = ValueKey('report-camera-scanned-place');

  /// How long the check shows before the step turns back to Photo.
  static const Duration foundPause = Duration(milliseconds: 1200);

  @override
  ConsumerState<CameraStep> createState() => _CameraStepState();
}

sealed class _CameraState {
  const _CameraState();
}

class _Opening extends _CameraState {
  const _Opening();
}

class _Open extends _CameraState {
  const _Open(this.session);
  final CameraSession session;
}

class _Unavailable extends _CameraState {
  const _Unavailable(this.failure);
  final Failure failure;
}

/// Taking photos, or reading a room's QR code.
enum _Mode { photo, scan }

/// Where a scan stands.
sealed class _Scan {
  const _Scan();
}

class _Looking extends _Scan {
  const _Looking();
}

class _Checking extends _Scan {
  const _Checking();
}

class _Found extends _Scan {
  const _Found(this.place);
  final String place;
}

class _NotTaken extends _Scan {
  const _NotTaken(this.message);
  final String message;
}

class _CameraStepState extends ConsumerState<CameraStep>
    with WidgetsBindingObserver {
  _CameraState _camera = const _Opening();
  _Mode _mode = _Mode.photo;
  _Scan _scan = const _Looking();

  /// Whether the photo camera has closed, so the QR reader can open.
  bool _readerReady = false;

  /// The reader's torch (2026-12-10): whether the camera has one, and
  /// whether it is on. Off again each time the reader opens.
  bool _readerHasTorch = false;
  bool _readerTorchOn = false;

  /// A code just refused, not tried again for a few seconds: the reader
  /// sends it many times a second while it is in view.
  String? _refusedCode;
  Timer? _refusedTimer;
  Timer? _backToPhoto;
  bool _taking = false;
  bool _lightOn = false;
  bool _flash = false;

  /// Bumped on every open and close, so an open that finishes after the
  /// step has moved on closes what it opened instead of showing it.
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_open());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _refusedTimer?.cancel();
    _backToPhoto?.cancel();
    unawaited(_close(update: false));
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        unawaited(_close());
      case AppLifecycleState.resumed:
        // The QR reader opens and closes itself.
        if (_mode == _Mode.photo && _camera is! _Open) unawaited(_open());
      case AppLifecycleState.detached:
        break;
    }
  }

  Future<void> _open() async {
    final generation = ++_generation;
    if (mounted) setState(() => _camera = const _Opening());
    final result = await ref.read(cameraServiceProvider).open();
    if (!mounted || generation != _generation) {
      if (result case Success(value: final session)) {
        await session.close();
      }
      return;
    }
    setState(() {
      _lightOn = false;
      _camera = switch (result) {
        Success(value: final session) => _Open(session),
        Error(:final failure) => _Unavailable(failure),
      };
    });
  }

  Future<void> _close({bool update = true}) async {
    _generation++;
    final camera = _camera;
    if (camera is! _Open) return;
    _camera = const _Opening();
    _lightOn = false;
    if (update && mounted) setState(() {});
    await camera.session.close();
  }

  /// To the QR reader: the photo camera closes first.
  Future<void> _toScan() async {
    if (_mode == _Mode.scan || !widget.enabled) return;
    setState(() {
      _mode = _Mode.scan;
      _scan = const _Looking();
      _readerReady = false;
      _readerHasTorch = false;
      _readerTorchOn = false;
      _refusedCode = null;
    });
    await _close();
    if (mounted && _mode == _Mode.scan) setState(() => _readerReady = true);
  }

  /// Back to taking photos.
  void _toPhoto() {
    _backToPhoto?.cancel();
    if (_mode == _Mode.photo || !mounted) return;
    setState(() {
      _mode = _Mode.photo;
      _readerReady = false;
      _readerTorchOn = false;
    });
    unawaited(_open());
  }

  Future<void> _onCode(String code) async {
    final apply = widget.onScanCode;
    if (apply == null ||
        _mode != _Mode.scan ||
        _scan is _Checking ||
        _scan is _Found ||
        code == _refusedCode) {
      return;
    }
    setState(() => _scan = const _Checking());
    final result = await apply(code);
    if (!mounted || _mode != _Mode.scan) return;
    switch (result) {
      case Success(value: final place):
        unawaited(HapticFeedback.mediumImpact());
        setState(() => _scan = _Found(place));
        _backToPhoto = Timer(CameraStep.foundPause, _toPhoto);
      case Error(:final failure):
        setState(() {
          _scan = _NotTaken(failure.message);
          _refusedCode = code;
        });
        _refusedTimer?.cancel();
        _refusedTimer = Timer(const Duration(seconds: 3), () {
          _refusedCode = null;
        });
    }
  }

  bool get _full => widget.photos.length >= ReportFormController.maxPhotos;

  Future<void> _take() async {
    final camera = _camera;
    if (camera is! _Open || _taking || _full || !widget.enabled) return;
    setState(() => _taking = true);
    unawaited(_showFlash());
    final result = await camera.session.takePicture();
    if (!mounted) return;
    setState(() => _taking = false);
    switch (result) {
      case Success(value: final photo):
        widget.onTaken(photo);
      case Error(:final failure):
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(failure.message)));
    }
  }

  /// A brief white flash that the photo was taken; none under reduced
  /// motion.
  Future<void> _showFlash() async {
    if (MediaQuery.disableAnimationsOf(context)) return;
    setState(() => _flash = true);
    await Future<void>.delayed(const Duration(milliseconds: 90));
    if (mounted) setState(() => _flash = false);
  }

  Future<void> _toggleLight() async {
    final camera = _camera;
    if (camera is! _Open) return;
    final on = !_lightOn;
    setState(() => _lightOn = on);
    await camera.session.setLight(on: on);
  }

  @override
  Widget build(BuildContext context) {
    final camera = _camera;
    final hasPhotos = widget.photos.isNotEmpty;
    final scanning = _mode == _Mode.scan;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            if (scanning)
              _readerReady
                  ? ref.read(qrScanViewProvider)(
                      onCode: _onCode,
                      torchOn: _readerTorchOn,
                      onHasTorch: (has) {
                        if (mounted && has != _readerHasTorch) {
                          setState(() => _readerHasTorch = has);
                        }
                      },
                    )
                  : const Center(
                      child: CircularProgressIndicator(color: Colors.white),
                    )
            else
              switch (camera) {
                _Open(:final session) => session.buildPreview(),
                _Opening() => const Center(
                  child: CircularProgressIndicator(color: Colors.white),
                ),
                _Unavailable(:final failure) => _NoCamera(
                  failure: failure,
                  onRetry: _open,
                  onSettings: ref.read(cameraServiceProvider).openSettings,
                ),
              },
            IgnorePointer(
              child: AnimatedOpacity(
                opacity: _flash ? 0.7 : 0,
                duration: const Duration(milliseconds: 80),
                child: const ColoredBox(color: Colors.white),
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  _TopBar(
                    onClose: widget.onClose,
                    title: scanning
                        ? "Scan the room's QR code"
                        : 'Take a photo of the damage',
                    light: scanning
                        ? (_readerHasTorch ? _readerTorchOn : null)
                        : camera is _Open && camera.session.hasLight
                        ? _lightOn
                        : null,
                    onLight: scanning
                        ? () => setState(() => _readerTorchOn = !_readerTorchOn)
                        : _toggleLight,
                  ),
                  if (widget.onScanCode != null)
                    _ModeSwitch(
                      scanning: scanning,
                      onPhoto: _toPhoto,
                      onScan: widget.enabled ? _toScan : null,
                    ),
                  if (!scanning && widget.scannedPlace != null) ...[
                    const SizedBox(height: 10),
                    _PlaceChip(place: widget.scannedPlace!),
                  ],
                  if (scanning) ...[
                    const Spacer(),
                    const _ScanFrame(),
                    const Spacer(),
                    _ScanStatus(scan: _scan),
                    const SizedBox(height: 40),
                  ] else ...[
                    const Spacer(),
                    if (hasPhotos)
                      _Thumbnails(
                        photos: widget.photos,
                        onRemove: widget.enabled ? widget.onRemove : null,
                      ),
                    _Hint(count: widget.photos.length),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(28, 0, 28, 28),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _RoundAction(
                            key: CameraStep.galleryKey,
                            icon: Icons.file_upload_outlined,
                            label: 'Upload',
                            tooltip: 'Choose from gallery',
                            onPressed: widget.enabled && !_full
                                ? widget.onGallery
                                : null,
                          ),
                          _Shutter(
                            onPressed:
                                camera is _Open &&
                                    !_taking &&
                                    !_full &&
                                    widget.enabled
                                ? _take
                                : null,
                          ),
                          _NextButton(
                            visible: hasPhotos,
                            onPressed: widget.enabled ? widget.onNext : null,
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// ✕ to leave, the step's name, and the light where the camera has one.
class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.onClose,
    required this.title,
    required this.light,
    required this.onLight,
  });

  final VoidCallback onClose;
  final String title;

  /// Whether the light is on; null when there is no light to offer.
  final bool? light;
  final VoidCallback onLight;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0x99000000), Color(0x00000000)],
      ),
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 16),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Close',
            onPressed: onClose,
            icon: const Icon(Icons.close_rounded, color: Colors.white),
          ),
          Expanded(
            child: Column(
              children: [
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Step 1 of 3',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ],
            ),
          ),
          if (light case final on?)
            IconButton(
              tooltip: on ? 'Turn the light off' : 'Turn the light on',
              isSelected: on,
              onPressed: onLight,
              icon: Icon(
                on ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                color: on ? AppColors.accentGold : Colors.white,
              ),
            )
          else
            const SizedBox(width: 48),
        ],
      ),
    ),
  );
}

/// Photo | Scan room QR, under the top bar (2026-12-10).
class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({
    required this.scanning,
    required this.onPhoto,
    required this.onScan,
  });

  final bool scanning;
  final VoidCallback onPhoto;
  final VoidCallback? onScan;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(3),
    decoration: const BoxDecoration(
      color: Color(0x99000000),
      borderRadius: AppRadius.pill,
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _ModeOption(
          key: CameraStep.photoModeKey,
          icon: Icons.photo_camera_outlined,
          label: 'Photo',
          selected: !scanning,
          onPressed: onPhoto,
        ),
        _ModeOption(
          key: CameraStep.scanModeKey,
          icon: Icons.qr_code_scanner_rounded,
          label: 'Scan room QR',
          selected: scanning,
          onPressed: onScan,
        ),
      ],
    ),
  );
}

class _ModeOption extends StatelessWidget {
  const _ModeOption({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onPressed,
    super.key,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final ink = selected ? AppColors.indigo800 : Colors.white;
    return Semantics(
      button: true,
      selected: selected,
      enabled: onPressed != null,
      label: label,
      excludeSemantics: true,
      child: Opacity(
        opacity: onPressed == null && !selected ? 0.5 : 1,
        child: Material(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: AppRadius.pill,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: selected ? null : onPressed,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 18, color: ink),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: TextStyle(
                      color: ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The room a scan chose, while taking photos: it is already filled in.
class _PlaceChip extends StatelessWidget {
  const _PlaceChip({required this.place});

  final String place;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 24),
    child: Container(
      key: CameraStep.scannedPlaceKey,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: const BoxDecoration(
        color: Color(0x99000000),
        borderRadius: AppRadius.pill,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.place_rounded,
            size: 16,
            color: AppColors.accentGold,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              place,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 13),
            ),
          ),
        ],
      ),
    ),
  );
}

/// The square the code is held inside.
class _ScanFrame extends StatelessWidget {
  const _ScanFrame();

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      width: 240,
      height: 240,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white, width: 3),
      ),
    ),
  );
}

/// What the reader is doing: looking, checking a code, the room found, or
/// why a code was not taken. Read out as it changes.
class _ScanStatus extends StatelessWidget {
  const _ScanStatus({required this.scan});

  final _Scan scan;

  @override
  Widget build(BuildContext context) {
    final (icon, text, fill) = switch (scan) {
      _Looking() => (
        null,
        "Point at the GSUhub QR sticker on the room's door.",
        const Color(0x99000000),
      ),
      _Checking() => (null, 'Checking the code…', const Color(0x99000000)),
      _Found(:final place) => (
        Icons.check_circle_rounded,
        place,
        AppColors.success,
      ),
      _NotTaken(:final message) => (
        Icons.error_outline_rounded,
        message,
        AppColors.error,
      ),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Semantics(
        liveRegion: true,
        child: Container(
          key: CameraStep.scanStatusKey,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(color: fill, borderRadius: AppRadius.large),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 20, color: Colors.white),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// How many photos there are, and how many more fit.
class _Hint extends StatelessWidget {
  const _Hint({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    const max = ReportFormController.maxPhotos;
    final text = switch (count) {
      0 => 'Take up to $max photos, or upload them from your gallery.',
      max => '$max of $max photos: the most a report can have.',
      _ => '$count of $max photos. Tap the check to go on.',
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: const BoxDecoration(
          color: Color(0x99000000),
          borderRadius: AppRadius.pill,
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white, fontSize: 13),
        ),
      ),
    );
  }
}

/// The photos so far, each with a badge to remove it.
class _Thumbnails extends StatelessWidget {
  const _Thumbnails({required this.photos, required this.onRemove});

  final List<DraftPhoto> photos;
  final ValueChanged<int>? onRemove;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 76,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      itemCount: photos.length,
      separatorBuilder: (_, _) => const SizedBox(width: 10),
      itemBuilder: (context, index) {
        final photo = photos[index];
        return DraftPhotoThumb(
          key: ValueKey('camera-photo-${photo.id}'),
          photo: photo,
          size: 60,
          label: 'Photo ${index + 1}',
          onRemove: onRemove == null ? null : () => onRemove!(photo.id),
        );
      },
    ),
  );
}

/// A photo in the report, small, with a badge to remove it where it can
/// be removed. On the camera step and the details step's summary.
class DraftPhotoThumb extends StatelessWidget {
  const DraftPhotoThumb({
    required this.photo,
    required this.size,
    required this.label,
    this.onRemove,
    super.key,
  });

  final DraftPhoto photo;
  final double size;
  final String label;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Semantics(
          image: true,
          label: label,
          child: ClipRRect(
            borderRadius: AppRadius.medium,
            child: Image.memory(
              photo.photo.bytes,
              width: size,
              height: size,
              fit: BoxFit.cover,
              cacheWidth: (size * 3).round(),
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => Container(
                width: size,
                height: size,
                color: AppColors.surfaceMuted,
                alignment: Alignment.center,
                child: Icon(Icons.image_rounded, color: AppColors.textFaint),
              ),
            ),
          ),
        ),
        if (onRemove != null)
          Positioned(
            top: -10,
            right: -10,
            child: IconButton(
              tooltip: 'Remove ${label.toLowerCase()}',
              onPressed: onRemove,
              visualDensity: VisualDensity.compact,
              icon: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: AppColors.error,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
                child: const Icon(
                  Icons.close_rounded,
                  size: 14,
                  color: Colors.white,
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// The white shutter in the middle.
class _Shutter extends StatelessWidget {
  const _Shutter({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Tooltip(
      message: 'Take photo',
      child: Semantics(
        button: true,
        enabled: enabled,
        label: 'Take photo',
        excludeSemantics: true,
        child: GestureDetector(
          key: CameraStep.shutterKey,
          onTap: onPressed,
          child: AnimatedOpacity(
            opacity: enabled ? 1 : 0.4,
            duration: const Duration(milliseconds: 150),
            child: Container(
              width: 78,
              height: 78,
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 4),
              ),
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A round button with a caption beneath, beside the shutter.
class _RoundAction extends StatelessWidget {
  const _RoundAction({
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.onPressed,
    this.fill = const Color(0x33FFFFFF),
    this.iconColor = Colors.white,
    super.key,
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color fill;
  final Color iconColor;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 72,
    child: Opacity(
      opacity: onPressed == null ? 0.4 : 1,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Tooltip(
            message: tooltip,
            child: Semantics(
              button: true,
              enabled: onPressed != null,
              label: tooltip,
              excludeSemantics: true,
              child: Material(
                color: fill,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onPressed,
                  child: SizedBox.square(
                    dimension: 56,
                    child: Icon(icon, color: iconColor, size: 28),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          ExcludeSemantics(
            child: Text(
              label,
              style: const TextStyle(color: Colors.white, fontSize: 13),
            ),
          ),
        ],
      ),
    ),
  );
}

/// The gold check on the right, which pops in with the first photo.
class _NextButton extends StatelessWidget {
  const _NextButton({required this.visible, required this.onPressed});

  final bool visible;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final button = _RoundAction(
      key: CameraStep.nextKey,
      icon: Icons.check_rounded,
      label: 'Next',
      tooltip: 'Next',
      fill: AppColors.accentGold,
      iconColor: AppColors.indigo800,
      onPressed: onPressed,
    );
    return SizedBox(
      width: 72,
      child: AnimatedScale(
        scale: visible ? 1 : 0,
        duration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 220),
        curve: Curves.easeOutBack,
        child: visible ? button : const SizedBox(height: 82),
      ),
    );
  }
}

/// In place of the picture when the camera cannot open: why, and what to
/// do. The gallery below still works.
class _NoCamera extends StatelessWidget {
  const _NoCamera({
    required this.failure,
    required this.onRetry,
    required this.onSettings,
  });

  final Failure failure;
  final VoidCallback onRetry;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final refused = failure is PermissionFailure;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.no_photography_outlined,
              color: Colors.white70,
              size: 48,
            ),
            const SizedBox(height: 16),
            Text(
              failure.message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 15),
            ),
            const SizedBox(height: 8),
            const Text(
              'You can still upload photos from your gallery below.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70, fontSize: 13),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: onRetry,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.accentGold,
                foregroundColor: AppColors.indigo800,
              ),
              child: Text(refused ? 'Allow camera' : 'Try again'),
            ),
            if (refused)
              TextButton(
                onPressed: onSettings,
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                child: const Text('Open settings'),
              ),
          ],
        ),
      ),
    );
  }
}
