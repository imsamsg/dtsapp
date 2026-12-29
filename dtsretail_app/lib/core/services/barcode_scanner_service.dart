import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../widgets/scan_frame_overlay.dart';
import '../widgets/scanned_items_panel.dart';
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

/// The code to use when the camera sees several, as on a book with a price
/// label: a product barcode first, then the largest.
@visibleForTesting
String? bestBarcode(List<Barcode> barcodes) {
  const product = {BarcodeFormat.ean13, BarcodeFormat.ean8, BarcodeFormat.upcA, BarcodeFormat.upcE};
  (bool, double) rank(Barcode code) => (product.contains(code.format), code.size.width * code.size.height);
  Barcode? best;
  for (final code in barcodes) {
    if (code.rawValue?.isEmpty ?? true) continue;
    if (best == null) {
      best = code;
      continue;
    }
    final (isProduct, area) = rank(code);
    final (bestIsProduct, bestArea) = rank(best);
    if (isProduct == bestIsProduct ? area > bestArea : isProduct) best = code;
  }
  return best?.rawValue;
}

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

  /// Turns the box green for a moment after a scan.
  bool _found = false;
  Timer? _foundTimer;

  /// Android reads 640 x 480 pictures by default, too coarse for a small or
  /// distant barcode. An iPhone chooses its own size.
  static MobileScannerController _newController() =>
      MobileScannerController(cameraResolution: const Size(1080, 1920), formats: _formats);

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

  /// The camera reports a barcode several times a second while it is in view.
  /// It counts again only after it was out of view for this long.
  static const _outOfView = Duration(milliseconds: 1500);
  final Map<String, DateTime> _lastSeen = {};

  /// Scans wait their turn here, so none is lost while a product is looked up.
  Future<void> _queue = Future.value();
  int _waiting = 0;

  /// Newest first, one per product.
  final List<ScannedItem> _items = [];
  int _scans = 0;
  String? _problem;

  void _onDetect(BarcodeCapture capture) {
    // The camera can report again before the page has closed.
    if (_handled) return;
    final barcode = bestBarcode(capture.barcodes);
    if (barcode == null) return;
    if (widget.onCode == null) {
      _handled = true;
      _showFound(then: () => Navigator.of(context).pop(barcode));
      return;
    }
    final now = DateTime.now();
    final seen = _lastSeen[barcode];
    _lastSeen[barcode] = now;
    if (seen == null || now.difference(seen) > _outOfView) _add(barcode);
  }

  /// Kept here, as an iPhone reports its zoom only after the first change.
  bool _zoomedIn = false;

  void _toggleZoom() {
    setState(() => _zoomedIn = !_zoomedIn);
    unawaited(_controller.setZoomScale(_zoomedIn ? .4 : 0));
  }

  /// The camera restarts without zoom, here and when the app is opened again.
  void _switchCamera() {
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
        then();
      }
    });
  }

  void _add(String barcode) {
    setState(() => _waiting++);
    _queue = _queue.then((_) async {
      if (!mounted) return;
      final outcome = await widget.onCode!(barcode);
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
    final code = await showDialog<String>(context: context, builder: (_) => const TypeBarcodeDialog());
    // A barcode read behind the dialog already closes the page.
    if (code == null || !mounted || _handled) return;
    if (widget.onCode == null) {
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
          child: MobileScanner(
            key: ValueKey(_controller),
            controller: _controller,
            overlayBuilder: (_, _) => ScanFrameOverlay(found: _found),
            errorBuilder: (_, error, _) => ScannerProblem(
              accessDenied: error.errorCode == MobileScannerErrorCode.permissionDenied,
              onOpenSettings: ref.read(cameraAccessProvider).openSettings,
            ),
            onDetect: _onDetect,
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
