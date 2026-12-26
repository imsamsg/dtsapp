import 'package:dtsretail_app/core/widgets/scan_frame_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget app({required bool still}) => MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: still),
      child: const ScanFrameOverlay(),
    ),
  );

  testWidgets('moves the beam while scanning', (tester) async {
    await tester.pumpWidget(app(still: false));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.hasRunningAnimations, isTrue);
    expect(find.text('Line up the barcode inside the box'), findsOneWidget);
  });

  testWidgets('keeps the beam still when animations are turned off', (tester) async {
    await tester.pumpWidget(app(still: true));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.hasRunningAnimations, isFalse);
  });
}
