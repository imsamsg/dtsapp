import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/features/stock_pick/presentation/widgets/stock_pick_status_chip.dart';

void main() {
  testWidgets('shows the OPEN label', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: StockPickStatusChip(status: 'OPEN'))));
    expect(find.text('OPEN'), findsOneWidget);
  });

  testWidgets('shows the CLOSED label', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: StockPickStatusChip(status: 'CLOSED'))));
    expect(find.text('CLOSED'), findsOneWidget);
  });
}
