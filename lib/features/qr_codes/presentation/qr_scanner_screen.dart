import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Full-screen camera for reading a facility's QR code (manuscript §1.7).
///
/// The design has no frame for this, so it is plain Material and flagged
/// as such (Objective 3.C): the camera, a torch toggle, one line of
/// guidance, and a way back. It returns the first code it reads.
///
/// The personnel app (Objective 5.C) opens the same screen with its own
/// wording, reading barcodes as well (§1.5: "QR code or barcode scanning
/// for identifying and recording materials, tools, and equipment").
class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({
    super.key,
    this.title = 'Scan the room QR code',
    this.guidance =
        "Point the camera at the GSUhub QR sticker on the room's door.",
    this.fallback = 'choose the building and room instead',
    this.formats = const [BarcodeFormat.qrCode],
  });

  final String title;
  final String guidance;

  /// What to do instead when the camera cannot scan, ending the sentence
  /// "Allow it in your phone's Settings to scan, or …".
  final String fallback;

  final List<BarcodeFormat> formats;

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  late final _controller = MobileScannerController(formats: widget.formats);

  /// The scanner reports the same code many times a second; only the
  /// first may close the screen.
  bool _done = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_done) return;
    for (final barcode in capture.barcodes) {
      final value = barcode.rawValue;
      if (value != null && value.trim().isNotEmpty) {
        _done = true;
        Navigator.of(context).pop(value);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      title: Text(widget.title),
      actions: [
        IconButton(
          tooltip: 'Torch',
          onPressed: _controller.toggleTorch,
          icon: const Icon(Icons.flashlight_on_rounded),
        ),
      ],
    ),
    body: Stack(
      fit: StackFit.expand,
      children: [
        MobileScanner(
          controller: _controller,
          onDetect: _onDetect,
          errorBuilder: (context, error) =>
              _ScannerError(error: error, fallback: widget.fallback),
        ),
        Positioned(
          left: 24,
          right: 24,
          bottom: 32,
          child: Text(
            widget.guidance,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 14),
          ),
        ),
      ],
    ),
  );
}

class _ScannerError extends StatelessWidget {
  const _ScannerError({required this.error, required this.fallback});

  final MobileScannerException error;
  final String fallback;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Colors.black,
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          switch (error.errorCode) {
            MobileScannerErrorCode.permissionDenied =>
              "Camera access is blocked for GSUhub. Allow it in your phone's "
                  'Settings to scan, or $fallback.',
            MobileScannerErrorCode.unsupported =>
              "This device can't scan codes. ${_sentence(fallback)}.",
            _ => "The camera couldn't start. ${_sentence(fallback)}.",
          },
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white, fontSize: 14),
        ),
      ),
    ),
  );

  static String _sentence(String phrase) =>
      phrase.isEmpty ? phrase : phrase[0].toUpperCase() + phrase.substring(1);
}

/// The live QR reader inside the report's camera step (2026-12-10): the
/// "Scan room QR" side of its Photo | Scan room QR switch. Every code it
/// reads goes to [onCode]; the step decides what to do with it, and
/// ignores repeats (the reader sends the same code many times a second).
///
/// The torch (2026-12-10) follows [torchOn], switched from the step's top
/// bar; [onHasTorch] says whether the camera has one, so the step offers
/// the button only then. The reader stops while the app is in the
/// background and starts again on return. Only one camera is open at a
/// time: the step closes its photo camera before showing this.
class QrScanView extends StatefulWidget {
  const QrScanView({
    required this.onCode,
    required this.torchOn,
    required this.onHasTorch,
    super.key,
  });

  final ValueChanged<String> onCode;
  final bool torchOn;
  final ValueChanged<bool> onHasTorch;

  @override
  State<QrScanView> createState() => _QrScanViewState();
}

class _QrScanViewState extends State<QrScanView> with WidgetsBindingObserver {
  final MobileScannerController _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
  );
  bool? _hasTorch;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller.addListener(_onState);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.removeListener(_onState);
    unawaited(_controller.dispose());
    super.dispose();
  }

  @override
  void didUpdateWidget(QrScanView old) {
    super.didUpdateWidget(old);
    if (old.torchOn != widget.torchOn) unawaited(_applyTorch());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_controller.value.hasCameraPermission) return;
    switch (state) {
      case AppLifecycleState.resumed:
        unawaited(_controller.start());
      case AppLifecycleState.inactive:
        unawaited(_controller.stop());
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        break;
    }
  }

  /// Tells the step whether there is a torch, as the camera finds out.
  void _onState() {
    final has = _controller.value.torchState != TorchState.unavailable;
    if (has == _hasTorch) return;
    _hasTorch = has;
    widget.onHasTorch(has);
    if (has) unawaited(_applyTorch());
  }

  Future<void> _applyTorch() async {
    final torch = _controller.value.torchState;
    if (torch == TorchState.unavailable) return;
    if ((torch == TorchState.on) != widget.torchOn) {
      await _controller.toggleTorch();
    }
  }

  @override
  Widget build(BuildContext context) => MobileScanner(
    controller: _controller,
    onDetect: (capture) {
      for (final barcode in capture.barcodes) {
        final value = barcode.rawValue?.trim();
        if (value != null && value.isNotEmpty) {
          widget.onCode(value);
          return;
        }
      }
    },
    errorBuilder: (context, error) => _ScannerError(
      error: error,
      fallback: 'choose the building and room on the Location step',
    ),
  );
}

/// Builds the camera step's QR reader. A provider so tests can read a
/// code without a camera.
typedef QrScanViewBuilder = Widget Function({
  required ValueChanged<String> onCode,
  required bool torchOn,
  required ValueChanged<bool> onHasTorch,
});

final qrScanViewProvider = Provider<QrScanViewBuilder>(
  (ref) =>
      ({required onCode, required torchOn, required onHasTorch}) =>
          QrScanView(onCode: onCode, torchOn: torchOn, onHasTorch: onHasTorch),
);

/// Opens [QrScannerScreen] and returns what it read, or null when the
/// requestor backs out. A provider so tests can answer without a camera.
typedef QrScanLauncher = Future<String?> Function(BuildContext context);

final qrScanLauncherProvider = Provider<QrScanLauncher>(
  (ref) =>
      (context) => Navigator.of(context).push<String>(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => const QrScannerScreen(),
        ),
      ),
);

/// The personnel app's scanner (Objective 5.C): any code GSUhub prints,
/// QR or barcode, on a material, a tool, a room or equipment.
final personnelScanLauncherProvider = Provider<QrScanLauncher>(
  (ref) =>
      (context) => Navigator.of(context).push<String>(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => const QrScannerScreen(
            title: 'Scan a code',
            guidance:
                'Point the camera at the QR code or barcode on a material, a '
                'tool, a room or a piece of equipment.',
            fallback: 'pick the item from its list instead',
            formats: [BarcodeFormat.all],
          ),
        ),
      ),
);

/// The console's scanner, behind Scan QR on the Inventory page (Figure 15):
/// any code GSUhub prints, to open that material's or tool's record.
final consoleScanLauncherProvider = Provider<QrScanLauncher>(
  (ref) =>
      (context) => Navigator.of(context).push<String>(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => const QrScannerScreen(
            title: 'Scan a label',
            guidance: 'Hold the label of a material or tool up to the camera.',
            fallback: 'find it in the lists on this page instead',
            formats: [BarcodeFormat.all],
          ),
        ),
      ),
);
