import 'package:dtsretail_app/app/theme/app_theme.dart';
import 'package:dtsretail_app/features/product/domain/entities/product.dart';
import 'package:dtsretail_app/features/product/presentation/providers/product_insights_providers.dart';
import 'package:dtsretail_app/features/product/presentation/widgets/product_card.dart';
import 'package:dtsretail_app/shared/widgets/app_components.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final nett in [true, false]) {
    testWidgets('nett price: $nett', (tester) async {
      final product = Product(
        companyId: 'BAS',
        productTypeCode: 'BOOK',
        productCode: 'P1',
        productBarcode: '1',
        productTitle: 'Title',
        productBrand: '',
        isEnabled: true,
        isDiscontinued: false,
        priceWithGst: 2,
        priceWithoutGst: 2,
        cost: 1,
        uom: 'PCS',
        qtyOnHand: 4,
        isNettPrice: nett,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProviderScope(overrides: [canViewCostProvider.overrideWith((ref) async => false)], child: ProductCard(product: product, onTap: () {})),
          ),
        ),
      );

      expect(find.text('NETT'), nett ? findsOneWidget : findsNothing);
      final card = tester.widget<Material>(
        find.descendant(of: find.byType(AppCard), matching: find.byType(Material)).first,
      );
      // Only the price is marked; the card keeps its colour.
      expect(card.color, AppTokens.light.surface);
      expect(find.byKey(const Key('nett_price')), nett ? findsOneWidget : findsNothing);
    });
  }

  for (final promo in [true, false]) {
    testWidgets('promotion icon: $promo', (tester) async {
      final product = Product(
        companyId: 'BAS',
        productTypeCode: 'BOOK',
        productCode: 'P1',
        productBarcode: '1',
        productTitle: 'Title',
        productBrand: '',
        isEnabled: true,
        isDiscontinued: false,
        priceWithGst: 2,
        priceWithoutGst: 2,
        cost: 1,
        uom: 'PCS',
        qtyOnHand: 4,
        isOnPromo: promo,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProviderScope(overrides: [canViewCostProvider.overrideWith((ref) async => false)], child: ProductCard(product: product, onTap: () {})),
          ),
        ),
      );
      expect(find.byKey(const Key('promo_badge')), promo ? findsOneWidget : findsNothing);
    });
  }
}
