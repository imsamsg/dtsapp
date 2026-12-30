import 'dart:async';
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
  _FakeCamera([this.barcodesStream = const Stream.empty()]);

  @override
  final Stream<BarcodeCapture?> barcodesStream;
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
  test('reads the product barcode when several codes are in view', () {
    const price = Barcode(rawValue: '52999', format: BarcodeFormat.code128, size: Size(400, 200));
    const isbn = Barcode(rawValue: '9789814794534', format: BarcodeFormat.ean13, size: Size(200, 100));
    const farIsbn = Barcode(rawValue: '9780000000002', format: BarcodeFormat.ean13, size: Size(50, 20));
    expect(bestBarcode([price, farIsbn, isbn]), '9789814794534');
    expect(bestBarcode([price]), '52999');
    expect(bestBarcode([const Barcode(rawValue: '')]), isNull);
  });

  testWidgets('turns the box green on a scan, then returns the code once', (tester) async {
    final original = MobileScannerPlatform.instance;
    final codes = StreamController<BarcodeCapture?>.broadcast();
    MobileScannerPlatform.instance = _FakeCamera(codes.stream);
    addTearDown(() => MobileScannerPlatform.instance = original);
    final scanned = <String?>[];
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => scanned.add(await const BarcodeScannerService().scan(context)),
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
    const capture = BarcodeCapture(barcodes: [Barcode(rawValue: '1234567890128', format: BarcodeFormat.ean13)]);
    codes.add(capture);
    await tester.pump();
    expect(find.text('Barcode read'), findsNothing);
    codes.add(capture);
    await tester.pump();
    await tester.pump();
    expect(find.text('Barcode read'), findsOneWidget);
    expect(scanned, isEmpty);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(scanned, ['1234567890128']);
    expect(find.text('Scan'), findsOneWidget);
    await codes.close();
  });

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
      expect(tester.widget<MobileScanner>(find.byType(MobileScanner)).scanWindow, scanFrameRect(screen));
      expect(tester.getCenter(find.byTooltip('Close scanner')).dy, lessThan(80));
      expect(tester.takeException(), isNull);
    });
  }
}
