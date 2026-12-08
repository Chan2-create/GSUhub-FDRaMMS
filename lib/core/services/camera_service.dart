import 'package:flutter/widgets.dart';

import '../utils/result.dart';
import 'photo_picker_service.dart';

/// The live camera on the report's first step (2026-12-08): a view inside
/// the app with its own shutter, gallery and Next buttons, which the
/// system camera behind [PhotoPickerService] cannot carry.
///
/// An interface so widget tests can put a still picture in its place: a
/// test has no camera.
abstract interface class CameraService {
  /// Opens the back camera. Fails with a `PermissionFailure` when camera
  /// access has been refused, or another failure when there is no camera
  /// to open (a browser without one, an emulator).
  Future<Result<CameraSession>> open();

  /// Opens the phone's settings for GSUhub, where a camera refused for
  /// good can be allowed again.
  Future<void> openSettings();
}

/// An open camera. Closed with [close] when the step is left or the app
/// goes to the background.
abstract interface class CameraSession {
  /// The live view, filling the space it is given (cropped, not
  /// letterboxed).
  Widget buildPreview();

  /// Whether the camera has a light that can be switched on.
  bool get hasLight;

  /// Switches the light on or off. Ignored where there is none.
  Future<void> setLight({required bool on});

  /// Takes a photo, as JPEG bytes ready to attach.
  Future<Result<PickedPhoto>> takePicture();

  Future<void> close();
}
