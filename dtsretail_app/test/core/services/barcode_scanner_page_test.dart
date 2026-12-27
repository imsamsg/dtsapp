import 'package:dtsretail_app/core/services/barcode_scanner_service.dart';
import 'package:dtsretail_app/core/widgets/scan_frame_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
// The package does not export these two.
// ignore_for_file: implementation_imports
import 'package:mobile_scanner/src/mobile_scanner_view_attributes.dart';
import 'package:mobile_scanner/src/objects/start_options.dart';

class _FakeCamera extends MobileScannerPlatform {
  @override
  Stream<BarcodeCapture?> get barcodesStream => const Stream.empty();
  @override
  Stream<TorchState> get torchStateStream => const Stream.empty();
  @override
  Stream<double> get zoomScaleStateStream => const Stream.empty();
  @override
  Widget buildCameraView() => const ColoredBox(key: Key('camera'), color: Colors.green);
  @override
  Future<MobileScannerViewAttributes> start(StartOptions startOptions) async =>
      const MobileScannerViewAttributes(currentTorchMode: TorchState.off, size: Size(1080, 1920));
  @override
  Future<void> stop() async {}
  @override
  Future<void> updateScanWindow(Rect? window) async {}
  @override
  Future<void> dispose() async {}
}

void main() {
  for (final screen in const [Size(400, 860), Size(1000, 700)]) {
    testWidgets('fills a ${screen.width.toInt()} x ${screen.height.toInt()} screen', (tester) async {
      final original = MobileScannerPlatform.instance;
      MobileScannerPlatform.instance = _FakeCamera();
      addTearDown(() => MobileScannerPlatform.instance = original);
      tester.view
        ..physicalSize = screen
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () => const BarcodeScannerService().scan(context),
                child: const Text('Scan'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Scan'));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(tester.getSize(find.byType(MobileScanner)), screen);
      expect(tester.getSize(find.byType(ScanFrameOverlay)), screen);
      expect(tester.getCenter(find.byTooltip('Close scanner')).dy, lessThan(80));
      expect(tester.takeException(), isNull);
    });
  }
}
