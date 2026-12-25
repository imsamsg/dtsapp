import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/features/stock_pick/domain/entities/stock_pick.dart';
import 'package:dtsretail_app/features/stock_pick/presentation/widgets/stock_pick_card.dart';

const _pick = StockPick(
  companyId: 'BAS',
  branchId: 'BAS1',
  stockPickId: 'IP0001',
  status: 'OPEN',
  whseCode: 'BBPOS',
  stockPickDate: '2026-07-24',
  totalItems: 3,
  totalQty: 12,
  totalNettPrice: 359.8,
  totalNettCost: 156.9,
  dateUpdated: '2026-07-24T10:00:00',
  lines: [],
);

void main() {
  testWidgets('renders id, status, warehouse, item count, and total qty', (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: StockPickCard(stockPick: _pick, onTap: () => tapped = true))),
    );

    expect(find.text('IP0001'), findsOneWidget);
    expect(find.text('OPEN'), findsOneWidget);
    expect(find.text('BBPOS · 3 items'), findsOneWidget);
    expect(find.text('12.0'), findsOneWidget);

    await tester.tap(find.byType(InkWell));
    expect(tapped, isTrue);
  });
}
