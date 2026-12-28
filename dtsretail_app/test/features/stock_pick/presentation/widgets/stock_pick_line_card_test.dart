import 'package:dtsretail_app/features/product/presentation/providers/product_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/features/stock_pick/domain/entities/stock_pick_line.dart';
import 'package:dtsretail_app/features/stock_pick/presentation/widgets/stock_pick_line_card.dart';

const _line = StockPickLine(
  productCode: 'P001',
  productTypeCode: 'BOOK',
  productTitle: 'Test Product with a long name that needs two lines',
  priceWithGst: 10,
  cost: 5,
  qty: 3,
);

Future<void> _pump(WidgetTester tester, {ValueChanged<double>? onQtyChanged, VoidCallback? onRemove}) {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  return tester.pumpWidget(
    ProviderScope(
      overrides: [productDetailProvider.overrideWith((ref, _) => Future.error('no product'))],
      child: MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topCenter,
            child: StockPickLineCard(
              place: (first: true, last: true, wide: false),
              line: _line,
              companyId: 'BAS',
              onQtyChanged: onQtyChanged ?? (_) {},
              onRemove: onRemove ?? () {},
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('shows the item and its quantity on one compact row', (tester) async {
    await _pump(tester);

    expect(find.textContaining(r'$10.00 each'), findsOneWidget);
    final title = tester.getRect(find.text(_line.productTitle));
    final qty = tester.getRect(find.text('3'));
    expect(qty.left, greaterThan(title.right));
    expect(tester.getSize(find.byType(StockPickLineCard)).height, lessThan(100));
  });

  testWidgets('swiping left calls onRemove, swiping right does not', (tester) async {
    var removed = 0;
    await _pump(tester, onRemove: () => removed++);

    await tester.drag(find.text(_line.productTitle), const Offset(500, 0));
    await tester.pumpAndSettle();
    expect(removed, 0);

    await tester.drag(find.text(_line.productTitle), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(removed, 1);
  });

  testWidgets('typing or stepping the quantity calls onQtyChanged', (tester) async {
    final changes = <double>[];
    await _pump(tester, onQtyChanged: changes.add);

    await tester.enterText(find.byType(TextFormField), '7');
    await tester.tap(find.byTooltip('Increase quantity'));
    await tester.tap(find.byTooltip('Decrease quantity'));
    expect(changes, [7, 4, 2]);
  });
}
