import 'package:dtsretail_app/core/widgets/scanner_controls.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('hides the light button on phones without one', (tester) async {
    Widget bar(VoidCallback? onTorch) => MaterialApp(
      home: Scaffold(
        body: ScannerTopBar(onClose: () {}, torchOn: false, onTorch: onTorch),
      ),
    );
    await tester.pumpWidget(bar(() {}));
    expect(find.byTooltip('Turn light on'), findsOneWidget);
    await tester.pumpWidget(bar(null));
    expect(find.byTooltip('Turn light on'), findsNothing);
  });

  testWidgets('offers settings only when camera access was refused', (tester) async {
    var opened = 0;
    await tester.pumpWidget(MaterialApp(home: ScannerProblem(accessDenied: true, onOpenSettings: () => opened++)));
    await tester.tap(find.text('Open settings'));
    expect(opened, 1);
    await tester.pumpWidget(MaterialApp(home: ScannerProblem(accessDenied: false, onOpenSettings: () => opened++)));
    expect(find.text('Open settings'), findsNothing);
  });
}
