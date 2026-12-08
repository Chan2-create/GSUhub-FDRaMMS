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
class CameraStep extends ConsumerStatefulWidget {
  const CameraStep({
    required this.photos,
    required this.enabled,
    required this.onTaken,
    required this.onGallery,
    required this.onRemove,
    required this.onNext,
    required this.onClose,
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

  static const Key shutterKey = ValueKey('report-camera-shutter');
  static const Key galleryKey = ValueKey('report-camera-gallery');
  static const Key nextKey = ValueKey('report-camera-next');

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

class _CameraStepState extends ConsumerState<CameraStep>
    with WidgetsBindingObserver {
  _CameraState _camera = const _Opening();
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
        if (_camera is! _Open) unawaited(_open());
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

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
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
                    light: camera is _Open && camera.session.hasLight
                        ? _lightOn
                        : null,
                    onLight: _toggleLight,
                  ),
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
    required this.light,
    required this.onLight,
  });

  final VoidCallback onClose;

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
          const Expanded(
            child: Column(
              children: [
                Text(
                  'Take a photo of the damage',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 2),
                Text(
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
