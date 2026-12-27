import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../widgets/scan_frame_overlay.dart';
import '../widgets/scanner_controls.dart';
import 'camera_access.dart';

/// Exposed as a provider (rather than only via direct construction) so
/// widget tests can override it with a fake that returns fixed barcodes
/// without pushing the real camera UI, which has no test seam.
final barcodeScannerServiceProvider = Provider<BarcodeScannerService>((ref) => const BarcodeScannerService());

class BarcodeScannerService {
  const BarcodeScannerService();

  Future<String?> scan(BuildContext context) {
    return Navigator.of(context, rootNavigator: true).push<String>(
      MaterialPageRoute(builder: (_) => const _BarcodeScannerPage()),
    );
  }
}

class _BarcodeScannerPage extends ConsumerStatefulWidget {
  const _BarcodeScannerPage();

  @override
  ConsumerState<_BarcodeScannerPage> createState() => _BarcodeScannerPageState();
}

class _BarcodeScannerPageState extends ConsumerState<_BarcodeScannerPage> with WidgetsBindingObserver {
  var _controller = MobileScannerController();
  bool _handled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_controller.dispose());
    super.dispose();
  }

  /// [MobileScanner] leaves this to whoever owns the controller.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_controller.value.isInitialized) return;
    if (state == AppLifecycleState.inactive) {
      unawaited(_controller.stop());
    } else if (state == AppLifecycleState.resumed) {
      if (_controller.value.error?.errorCode == MobileScannerErrorCode.permissionDenied) {
        unawaited(_restartIfAllowed());
      } else {
        unawaited(_controller.start());
      }
    }
  }

  /// Closing the permission prompt also resumes the app, so starting again
  /// without this check would ask in a loop. A refused controller cannot be
  /// restarted, hence the new one.
  Future<void> _restartIfAllowed() async {
    if (!await ref.read(cameraAccessProvider).isGranted() || !mounted) return;
    final refused = _controller;
    setState(() => _controller = MobileScannerController());
    WidgetsBinding.instance.addPostFrameCallback((_) => refused.dispose());
  }

  void _onDetect(BarcodeCapture capture) {
    // Guard against duplicate onDetect calls firing before the pop completes.
    // MobileScanner's default DetectionSpeed.normal has ~250ms timeout,
    // so onDetect can fire again for the same barcode within that window.
    // If the push transition takes longer than 250ms, multiple pop() calls
    // can occur, which is a Navigator error. We ensure pop() fires only once.
    if (_handled) return;

    final barcode = capture.barcodes.firstOrNull?.rawValue;
    if (barcode != null) {
      _handled = true;
      Navigator.of(context).pop(barcode);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      // Without this the page takes the height of its only sized child, the top
      // bar, and the camera shrinks to a strip at the top.
      body: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: MobileScanner(
              key: ValueKey(_controller),
              controller: _controller,
              overlayBuilder: (_, _) => const ScanFrameOverlay(),
              errorBuilder: (_, error, _) => ScannerProblem(
                accessDenied: error.errorCode == MobileScannerErrorCode.permissionDenied,
                onOpenSettings: ref.read(cameraAccessProvider).openSettings,
              ),
              onDetect: _onDetect,
            ),
          ),
          ValueListenableBuilder(
            valueListenable: _controller,
            builder: (context, state, _) => Align(
              alignment: Alignment.topCenter,
              child: ScannerTopBar(
                onClose: () => Navigator.of(context).pop(),
                torchOn: state.torchState == TorchState.on,
                onTorch: state.isRunning && state.torchState != TorchState.unavailable ? _controller.toggleTorch : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
