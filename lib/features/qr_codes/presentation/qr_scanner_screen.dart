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
/// No controller is passed, so the reader stops and starts itself as the
/// app leaves and returns. Only one camera is open at a time: the step
/// closes its photo camera before showing this.
class QrScanView extends StatelessWidget {
  const QrScanView({required this.onCode, super.key});

  final ValueChanged<String> onCode;

  @override
  Widget build(BuildContext context) => MobileScanner(
    onDetect: (capture) {
      for (final barcode in capture.barcodes) {
        final value = barcode.rawValue?.trim();
        if (value != null && value.isNotEmpty) {
          onCode(value);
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
typedef QrScanViewBuilder = Widget Function(ValueChanged<String> onCode);

final qrScanViewProvider = Provider<QrScanViewBuilder>(
  (ref) =>
      (onCode) => QrScanView(onCode: onCode),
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
