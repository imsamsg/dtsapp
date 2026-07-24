// test/features/stock_pick/presentation/widgets/stock_pick_line_entry_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/features/stock_pick/domain/entities/stock_pick_line.dart';
import 'package:dtsretail_app/features/stock_pick/presentation/widgets/stock_pick_line_entry.dart';

const _line = StockPickLine(
  productCode: 'P001',
  productTypeCode: 'BOOK',
  productTitle: 'Test Product',
  priceWithGst: 10,
  cost: 5,
  qty: 3,
);

void main() {
  testWidgets('renders scan/search buttons and existing lines', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StockPickLineEntry(
            lines: const [_line],
            onScanPressed: () {},
            onSearchPressed: () {},
            onQtyChanged: (_, __) {},
            onRemove: (_) {},
          ),
        ),
      ),
    );

    expect(find.text('Scan barcode'), findsOneWidget);
    expect(find.text('Search product'), findsOneWidget);
    expect(find.text('Test Product'), findsOneWidget);
    expect(find.text('3.0'), findsOneWidget);
  });

  testWidgets('removing a line calls onRemove with its index', (tester) async {
    int? removedIndex;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StockPickLineEntry(
            lines: const [_line],
            onScanPressed: () {},
            onSearchPressed: () {},
            onQtyChanged: (_, __) {},
            onRemove: (index) => removedIndex = index,
          ),
        ),
      ),
    );

    await tester.tap(find.byIcon(Icons.delete_outline));
    expect(removedIndex, 0);
  });

  testWidgets('editing the qty field calls onQtyChanged with the parsed value', (tester) async {
    int? changedIndex;
    double? changedQty;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StockPickLineEntry(
            lines: const [_line],
            onScanPressed: () {},
            onSearchPressed: () {},
            onQtyChanged: (index, qty) {
              changedIndex = index;
              changedQty = qty;
            },
            onRemove: (_) {},
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextFormField), '7');
    expect(changedIndex, 0);
    expect(changedQty, 7);
  });
}
