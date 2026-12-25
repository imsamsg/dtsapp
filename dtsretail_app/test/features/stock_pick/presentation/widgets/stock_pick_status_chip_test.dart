import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/app/theme/app_theme.dart';
import 'package:dtsretail_app/features/stock_pick/presentation/widgets/stock_pick_status_chip.dart';

void main() {
  testWidgets('shows the OPEN label', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: StockPickStatusChip(status: 'OPEN'))));
    expect(find.text('OPEN'), findsOneWidget);
  });

  testWidgets('shows the APPROVED label', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: StockPickStatusChip(status: 'APPROVED'))));
    expect(find.text('APPROVED'), findsOneWidget);
  });

  testWidgets('shows the CLOSED label', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: StockPickStatusChip(status: 'CLOSED'))));
    expect(find.text('CLOSED'), findsOneWidget);
  });

  testWidgets('falls back gracefully for an unrecognized status', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: StockPickStatusChip(status: 'UNKNOWN'))));
    expect(find.text('UNKNOWN'), findsOneWidget);
  });

  test('stockPickStatusColor maps the three real lifecycle values', () {
    expect(stockPickStatusColor('OPEN'), AppColors.primary);
    expect(stockPickStatusColor('APPROVED'), AppColors.accent);
    expect(stockPickStatusColor('CLOSED'), AppColors.neutral);
    expect(stockPickStatusColor('UNKNOWN'), AppColors.neutral);
  });
}
