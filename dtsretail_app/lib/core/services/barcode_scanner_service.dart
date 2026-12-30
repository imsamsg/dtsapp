import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../widgets/scan_frame_overlay.dart';
import '../widgets/scanned_items_panel.dart';
import '../widgets/scanner_controls.dart';
import 'camera_access.dart';
import 'barcode_recognition.dart';
export 'barcode_recognition.dart' show bestBarcode;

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

  /// Stays open and hands every scan to [onCode], until the user is done.
  Future<void> scanMany(
    BuildContext context, {
    required String title,
    required Future<ScanOutcome> Function(String code) onCode,
  }) {
    return Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute(builder: (_) => _BarcodeScannerPage(title: title, onCode: onCode)),
    );
  }
}

/// The formats on products, shelf labels and receipts. Leaving out the rest
/// makes each frame quicker to read.
const _formats = [
  BarcodeFormat.ean13,
  BarcodeFormat.ean8,
  BarcodeFormat.upcA,
  BarcodeFormat.upcE,
  BarcodeFormat.code128,
  BarcodeFormat.code39,
  BarcodeFormat.code93,
  BarcodeFormat.codabar,
  BarcodeFormat.itf,
  BarcodeFormat.qrCode,
];

class _BarcodeScannerPage extends ConsumerStatefulWidget {
  const _BarcodeScannerPage({this.title = 'Scan barcode', this.onCode});

  final String title;

  /// Null closes the page on the first scan and returns the code.
  final Future<ScanOutcome> Function(String code)? onCode;

  @override
  ConsumerState<_BarcodeScannerPage> createState() => _BarcodeScannerPageState();
}

class _BarcodeScannerPageState extends ConsumerState<_BarcodeScannerPage> with WidgetsBindingObserver {
  var _controller = _newController();
  bool _handled = false;
  bool _typing = false;
  bool _suspended = false;
  final _recognition = BarcodeRecognition();

  /// Turns the box green for a moment after a scan.
  bool _found = false;
  Timer? _foundTimer;

  /// Android reads 640 x 480 pictures by default, too coarse for a small or
  /// distant barcode. An iPhone chooses its own size.
  static MobileScannerController _newController() =>
      MobileScannerController(
        cameraResolution: const Size(1080, 1920),
        formats: _formats,
        detectionSpeed: DetectionSpeed.normal,
        detectionTimeoutMs: 200,
      );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _foundTimer?.cancel();
    unawaited(_controller.dispose());
    super.dispose();
  }

  /// [MobileScanner] leaves this to whoever owns the controller.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _suspended = state != AppLifecycleState.resumed;
    _recognition.resetPending();
    if (!_controller.value.isInitialized) return;
    if (state == AppLifecycleState.inactive) {
      unawaited(_controller.stop());
    } else if (state == AppLifecycleState.resumed) {
      if (_controller.value.error?.errorCode == MobileScannerErrorCode.permissionDenied) {
        unawaited(_restartIfAllowed());
      } else {
        setState(() => _zoomedIn = false);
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
    setState(() => _controller = _newController());
    WidgetsBinding.instance.addPostFrameCallback((_) => refused.dispose());
  }

  /// Scans wait their turn here, so none is lost while a product is looked up.
  Future<void> _queue = Future.value();
  int _waiting = 0;

  /// Newest first, one per product.
  final List<ScannedItem> _items = [];
  int _scans = 0;
  String? _problem;

  void _onDetect(BarcodeCapture capture) {
    // The camera can report again before the page has closed.
    if (_handled || _typing || _suspended || !mounted) return;
    final barcode = _recognition.observe(capture.barcodes);
    if (barcode == null) return;
    if (widget.onCode == null) {
      _handled = true;
      _showFound(then: () => Navigator.of(context).pop(barcode));
      return;
    }
    _add(barcode);
  }

  /// Kept here, as an iPhone reports its zoom only after the first change.
  bool _zoomedIn = false;

  void _toggleZoom() {
    _recognition.resetPending();
    setState(() => _zoomedIn = !_zoomedIn);
    unawaited(_controller.setZoomScale(_zoomedIn ? .4 : 0));
  }

  /// The camera restarts without zoom, here and when the app is opened again.
  void _switchCamera() {
    _recognition.resetPending();
    setState(() => _zoomedIn = false);
    unawaited(_controller.switchCamera());
  }

  void _showFound({VoidCallback? then}) {
    unawaited(HapticFeedback.mediumImpact());
    unawaited(SystemSound.play(SystemSoundType.click));
    setState(() => _found = true);
    _foundTimer?.cancel();
    _foundTimer = Timer(Duration(milliseconds: then == null ? 600 : 250), () {
      if (then == null) {
        setState(() => _found = false);
      } else {
        if (mounted && ModalRoute.of(context)?.isCurrent == true) then();
      }
    });
  }

  void _add(String barcode) {
    setState(() => _waiting++);
    _queue = _queue.then((_) async {
      if (!mounted) return;
      ScanOutcome outcome;
      try {
        outcome = await widget.onCode!(barcode);
      } catch (_) {
        // A failed lookup must not poison the serialized queue.
        if (mounted) {
          setState(() {
            _waiting--;
            _problem = 'Could not process $barcode. Check the connection and scan again.';
          });
          unawaited(HapticFeedback.vibrate());
        }
        return;
      }
      if (!mounted) return;
      setState(() {
        _waiting--;
        _problem = outcome.problem;
        if (outcome.item case final item?) {
          _scans++;
          _items
            ..removeWhere((other) => other.id == item.id)
            ..insert(0, item);
        }
      });
      if (outcome.problem == null) {
        _showFound();
      } else {
        unawaited(HapticFeedback.vibrate());
      }
    });
  }

  Future<void> _type() async {
    if (_typing || _handled) return;
    _typing = true;
    _recognition.resetPending();
    String? code;
    try {
      code = await showDialog<String>(context: context, builder: (_) => const TypeBarcodeDialog());
    } finally {
      _typing = false;
      _recognition.resetPending();
    }
    if (code == null || !mounted || _handled) return;
    if (widget.onCode == null) {
      _handled = true;
      Navigator.of(context).pop(code);
    } else {
      _add(code);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: widget.onCode == null
          ? _camera()
          : LayoutBuilder(
              builder: (context, constraints) {
                final panel = ScannedItemsPanel(
                  items: _items,
                  scans: _scans,
                  isBusy: _waiting > 0,
                  problem: _problem,
                  onQtyChanged: (item, qty) => setState(() {
                    final index = _items.indexOf(item);
                    if (index != -1) _items[index] = item.setQty(qty);
                  }),
                  onDone: _waiting > 0 ? null : () => Navigator.of(context).pop(),
                );
                // Side by side when the phone or tablet is held sideways.
                return constraints.maxWidth > constraints.maxHeight
                    ? Row(
                        children: [
                          Expanded(child: _camera()),
                          SizedBox(width: constraints.maxWidth * .42, child: panel),
                        ],
                      )
                    : Column(
                        children: [
                          Expanded(child: _camera()),
                          SizedBox(height: constraints.maxHeight * .4, child: panel),
                        ],
                      );
              },
            ),
    );
  }

  Widget _camera() {
    // Without this the page takes the height of its only sized child, the top
    // bar, and the camera shrinks to a strip at the top.
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: LayoutBuilder(
            builder: (context, constraints) => MobileScanner(
              key: ValueKey(_controller),
              scanWindow: scanFrameRect(constraints.biggest),
              controller: _controller,
              overlayBuilder: (_, _) => ScanFrameOverlay(found: _found),
              errorBuilder: (_, error, _) => ScannerProblem(
                accessDenied: error.errorCode == MobileScannerErrorCode.permissionDenied,
                onOpenSettings: ref.read(cameraAccessProvider).openSettings,
              ),
              onDetect: _onDetect,
            ),
          ),
        ),
        ValueListenableBuilder(
          valueListenable: _controller,
          builder: (context, state, _) => Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              ScannerTopBar(
                title: widget.title,
                onClose: () => Navigator.of(context).pop(),
                torchOn: state.torchState == TorchState.on,
                onTorch: state.isRunning && state.torchState != TorchState.unavailable ? _controller.toggleTorch : null,
              ),
              ScannerBottomBar(
                onType: _type,
                zoomedIn: _zoomedIn,
                onZoom: state.isRunning ? _toggleZoom : null,
                // Null when the phone does not say how many cameras it has.
                onSwitchCamera: state.isRunning && (state.availableCameras ?? 2) > 1 ? _switchCamera : null,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
