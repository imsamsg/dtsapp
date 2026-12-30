import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/features/product/domain/entities/product.dart';
import 'package:dtsretail_app/features/product/presentation/providers/product_insights_providers.dart';
import 'package:dtsretail_app/features/product/presentation/widgets/product_card.dart';
import 'package:dtsretail_app/features/product/presentation/widgets/product_image.dart';

const _product = Product(
  companyId: 'BAS',
  productTypeCode: 'BOOK',
  productCode: 'X',
  productBarcode: '1234',
  productTitle: 'Test Product',
  productBrand: 'Acme',
  isEnabled: true,
  isDiscontinued: false,
  priceWithGst: 29.9,
  priceWithoutGst: 27.94,
  cost: 13.08,
  uom: 'CPY',
  qtyOnHand: 10,
);

void main() {
  testWidgets('shows title, code, unit and availability', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox(width: 300, height: 400, child: ProviderScope(overrides: [canViewCostProvider.overrideWith((ref) async => false)], child: ProductCard(product: _product, onTap: () {}))))));

    expect(find.text('Test Product'), findsOneWidget);
    expect(find.text('X'), findsOneWidget);
    expect(find.text('Book'), findsOneWidget);
    expect(find.text('In Stock'), findsOneWidget);
    expect(find.text('10'), findsOneWidget);
  });

  testWidgets('calls onTap when tapped', (tester) async {
    var tapped = false;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox(width: 300, height: 400, child: ProviderScope(overrides: [canViewCostProvider.overrideWith((ref) async => false)], child: ProductCard(product: _product, onTap: () => tapped = true))))));

    await tester.tap(find.byType(ProductCard));
    expect(tapped, isTrue);
  });

  testWidgets('does not show a status badge for an active product', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox(width: 300, height: 400, child: ProviderScope(overrides: [canViewCostProvider.overrideWith((ref) async => false)], child: ProductCard(product: _product, onTap: () {}))))));
    expect(find.text('Active'), findsNothing);
  });

  testWidgets('shows a Discontinued status badge when the product is discontinued', (tester) async {
    const discontinued = Product(
      companyId: 'BAS',
      productTypeCode: 'BOOK',
      productCode: 'X',
      productBarcode: '1234',
      productTitle: 'Test Product',
      productBrand: 'Acme',
      isEnabled: true,
      isDiscontinued: true,
      priceWithGst: 29.9,
      priceWithoutGst: 27.94,
      cost: 13.08,
      uom: 'CPY',
      qtyOnHand: 10,
    );

    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox(width: 300, height: 400, child: ProviderScope(overrides: [canViewCostProvider.overrideWith((ref) async => false)], child: ProductCard(product: discontinued, onTap: () {}))))));
    expect(find.text('Discontinued'), findsOneWidget);
  });

  testWidgets('picture touches the top and sides of the card', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: 180, height: 290, child: ProviderScope(overrides: [canViewCostProvider.overrideWith((ref) async => false)], child: ProductCard(product: _product, onTap: () {}))),
          ),
        ),
      ),
    );
    final card = tester.getRect(find.byType(ProductCard));
    final picture = tester.getRect(find.byType(ProductImage));
    expect(picture.topLeft, card.topLeft);
    expect(picture.right, card.right);
  });

  for (final allowed in [true, false]) {
    testWidgets('cost shown to users with the permission only: $allowed', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [canViewCostProvider.overrideWith((ref) async => allowed)],
          child: MaterialApp(
            home: Scaffold(
              body: SizedBox(width: 180, height: 272, child: ProductCard(product: _product, onTap: () {})),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text(r'S$ 29.90'), findsOneWidget);
      expect(find.text(r'S$ 13.08'), allowed ? findsOneWidget : findsNothing);
      expect(find.byIcon(Icons.lock_outline_rounded), allowed ? findsNothing : findsOneWidget);
    });
  }

  for (final scale in [1.0, 1.5, 2.0]) {
    testWidgets('fits its grid height at text size $scale', (tester) async {
      const long = Product(
        companyId: 'BAS',
        productTypeCode: 'STATIONERY',
        productCode: '2007786553',
        productBarcode: '2007786553123',
        productTitle: '1001 GARDEN PLANTS IN SINGAPORE 2ND EDITION 7TH PRINT WITH A LONG TITLE',
        productBrand: '',
        isEnabled: true,
        isDiscontinued: true,
        priceWithGst: 12345.9,
        priceWithoutGst: 11326.5,
        cost: 10123.08,
        uom: 'CPY',
        qtyOnHand: -1234,
        isNettPrice: true,
        isOnPromo: true,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [canViewCostProvider.overrideWith((ref) async => true)],
          child: MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: Scaffold(
                body: Builder(
                  builder: (context) => SizedBox(
                    width: 175,
                    height: ProductCard.heightFor(context, width: 175),
                    child: ProductCard(product: long, onTap: () {}),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('No Stock'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
