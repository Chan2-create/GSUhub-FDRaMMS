import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../errors/failures.dart';
import '../../utils/result.dart';
import '../camera_service.dart';
import '../photo_picker_service.dart';

/// [CameraService] on the `camera` plugin: CameraX on Android, the
/// browser's camera on web.
class CameraPluginService implements CameraService {
  const CameraPluginService();

  /// 1080p: a JPEG of a few hundred kilobytes that still shows a cracked
  /// tile plainly, as the gallery's photos are scaled to 1920 for the same
  /// reason (`ImagePickerPhotoService.maxDimension`).
  static const ResolutionPreset resolution = ResolutionPreset.veryHigh;

  /// How long the list of cameras may take. Not the opening itself, which
  /// waits on the permission prompt for as long as the requestor takes.
  static const Duration listTimeout = Duration(seconds: 10);

  @override
  Future<Result<CameraSession>> open() async {
    CameraController? controller;
    try {
      // A camera that never answers would leave the step spinning; after
      // this long it says so, and the gallery is still there.
      final cameras = await availableCameras().timeout(listTimeout);
      if (cameras.isEmpty) {
        return const Result.failure(
          ValidationFailure(
            'No camera is available. Choose a photo from your gallery '
            'instead.',
          ),
        );
      }
      final back = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      controller = CameraController(back, resolution, enableAudio: false);
      await controller.initialize();
      // The light starts off, whatever the camera last had.
      if (!kIsWeb) {
        try {
          await controller.setFlashMode(FlashMode.off);
        } on Object {
          // No flash on this camera; the light button stays hidden.
        }
      }
      return Result.success(_PluginSession(controller));
    } on CameraException catch (error) {
      await controller?.dispose();
      return Result.failure(_failureFor(error));
    } on TimeoutException {
      return const Result.failure(
        UnknownFailure(
          "The camera didn't answer. Try again, or upload from your gallery.",
        ),
      );
    } on Object catch (error) {
      await controller?.dispose();
      return Result.failure(
        UnknownFailure("Couldn't open the camera. ($error)"),
      );
    }
  }

  @override
  Future<void> openSettings() async {
    await openAppSettings();
  }

  static Failure _failureFor(CameraException error) {
    final code = error.code.toLowerCase();
    if (code.contains('denied') || code.contains('permission')) {
      return const PermissionFailure(
        'Camera access is blocked for GSUhub. Allow it to take a photo, or '
        'choose one from your gallery.',
      );
    }
    return UnknownFailure("Couldn't open the camera. (${error.code})");
  }
}

class _PluginSession implements CameraSession {
  _PluginSession(this._controller);

  final CameraController _controller;
  bool _closed = false;

  @override
  Widget buildPreview() => _CoverPreview(controller: _controller);

  // The plugin cannot say whether a camera has a flash; a phone's back
  // camera nearly always does, and a browser's never offers one here.
  @override
  bool get hasLight => !kIsWeb;

  @override
  Future<void> setLight({required bool on}) async {
    if (_closed || !hasLight) return;
    try {
      await _controller.setFlashMode(on ? FlashMode.torch : FlashMode.off);
    } on Object {
      // No flash after all: the button does nothing rather than fail.
    }
  }

  @override
  Future<Result<PickedPhoto>> takePicture() async {
    if (_closed) {
      return const Result.failure(UnknownFailure('The camera is closed.'));
    }
    try {
      final file = await _controller.takePicture();
      final name = file.name.isEmpty
          ? 'photo_${DateTime.now().millisecondsSinceEpoch}.jpg'
          : file.name;
      return Result.success(
        PickedPhoto(
          bytes: await file.readAsBytes(),
          fileName: name,
          mimeType: 'image/jpeg',
        ),
      );
    } on Object catch (error) {
      return Result.failure(
        UnknownFailure("Couldn't take the photo. Try again. ($error)"),
      );
    }
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _controller.dispose();
  }
}

/// The camera's picture filling its box, cropped at the edges rather than
/// letterboxed, upright on a phone held upright.
class _CoverPreview extends StatelessWidget {
  const _CoverPreview({required this.controller});

  final CameraController controller;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<CameraValue>(
    valueListenable: controller,
    builder: (context, value, _) {
      if (!value.isInitialized || value.previewSize == null) {
        return const ColoredBox(color: Colors.black);
      }
      // The preview size is the sensor's, landscape; [CameraPreview] turns
      // it upright, so its height is the width times this ratio.
      final sensorRatio = value.aspectRatio;
      return ClipRect(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: 1000,
            height: 1000 * sensorRatio,
            child: CameraPreview(controller),
          ),
        ),
      );
    },
  );
}
