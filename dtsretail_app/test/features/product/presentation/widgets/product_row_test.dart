import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/features/product/domain/entities/product.dart';
import 'package:dtsretail_app/features/product/presentation/widgets/product_row.dart';

const _product = Product(
  companyId: 'BAS',
  productTypeCode: 'BOOK',
  productCode: 'P001',
  productBarcode: '9991234567',
  productTitle: 'Sample Product',
  productBrand: 'Acme',
  isEnabled: true,
  isDiscontinued: false,
  priceWithGst: 12.5,
  priceWithoutGst: 11.5,
  cost: 6,
  uom: 'EA',
  qtyOnHand: 42,
);

void main() {
  testWidgets('shows title, code, barcode, and qty on hand', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: ProductRow(place: (first: true, last: true, wide: false), showBarcode: true, product: _product, onTap: () {}))),
    );

    expect(find.text('Sample Product'), findsOneWidget);
    expect(find.textContaining('P001'), findsOneWidget);
    expect(find.textContaining('9991234567'), findsOneWidget);
    expect(find.textContaining('42'), findsOneWidget);
  });

  testWidgets('calls onTap when tapped', (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: ProductRow(place: (first: true, last: true, wide: false), showBarcode: true, product: _product, onTap: () => tapped = true))),
    );

    await tester.tap(find.byType(ProductRow));
    expect(tapped, isTrue);
  });

  testWidgets('omits the barcode row when the product has no barcode', (tester) async {
    const noBarcode = Product(
      companyId: 'BAS',
      productTypeCode: 'BOOK',
      productCode: 'P002',
      productBarcode: '',
      productTitle: 'No Barcode Product',
      productBrand: '',
      isEnabled: true,
      isDiscontinued: false,
      priceWithGst: 5,
      priceWithoutGst: 4.5,
      cost: 2,
      uom: 'EA',
      qtyOnHand: 0,
    );

    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: ProductRow(place: (first: true, last: true, wide: false), showBarcode: true, product: noBarcode, onTap: () {}))),
    );

    expect(find.text('No Barcode Product'), findsOneWidget);
    expect(find.textContaining('P002'), findsOneWidget);
    expect(find.textContaining('·'), findsNothing);
  });
}
