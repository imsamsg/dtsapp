import 'package:dtsretail_app/features/authentication/domain/entities/auth_session.dart';
import 'package:dtsretail_app/features/authentication/presentation/providers/auth_providers.dart';
import 'package:dtsretail_app/features/product/data/models/product_dto.dart';
import 'package:dtsretail_app/features/product/domain/entities/product.dart';
import 'package:dtsretail_app/features/product/presentation/pages/product_edit_page.dart';
import 'package:dtsretail_app/features/product/presentation/providers/product_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _product = Product(
  companyId: 'BAS', productTypeCode: 'BOOK', productCode: 'P1', productBarcode: '111', productTitle: 'Old title',
  productBrand: '', isEnabled: true, isDiscontinued: false, priceWithGst: 2.2, priceWithoutGst: 2, cost: 1,
  uom: 'PCS', qtyOnHand: 4,
);

class _Auth extends StateNotifier<AuthState> implements AuthStateNotifier {
  _Auth()
    : super(AuthAuthenticated(AuthSession(
        loginId: 'SAM', firstName: 'Sam', lastName: 'Tan', fullName: 'Sam Tan', companyId: 'BAS', branchId: 'BAS1',
        roleName: 'STAFF', features: const [], accessToken: 'a', refreshToken: 'r',
        accessTokenExpiresAt: DateTime(2100),
      )));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('reads the discontinued flag under the server spelling', () {
    final dto = ProductDto.fromJson({
      'companyId': 'BAS', 'productTypeCode': 'BOOK', 'productCode': 'P1', 'discountinueYN': true,
    });
    expect(dto.discontinueYN, isTrue);
  });

  testWidgets('saves only the fields that changed', (tester) async {
    Map<String, dynamic>? sent;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((ref) => _Auth()),
          productDetailProvider.overrideWith((ref, args) async => _product),
          productUpdaterProvider.overrideWithValue(({
            required companyId,
            required productTypeCode,
            required productCode,
            required changes,
            required userId,
          }) async => sent = changes),
        ],
        child: const MaterialApp(home: ProductEditPage(companyId: 'BAS', productTypeCode: 'BOOK', productCode: 'P1')),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('productPriceWgst')), '2.50');
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    expect(sent, {'productPriceWgst': 2.5});
  });
}
