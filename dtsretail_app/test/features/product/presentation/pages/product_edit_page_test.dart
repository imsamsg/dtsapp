import 'dart:convert';
import 'package:dtsretail_app/core/api/api_exception.dart';
import 'package:dtsretail_app/features/authentication/domain/entities/auth_session.dart';
import 'package:dtsretail_app/features/authentication/presentation/providers/auth_providers.dart';
import 'package:dtsretail_app/features/product/data/models/product_dto.dart';
import 'package:dtsretail_app/features/product/domain/entities/product.dart';
import 'package:dtsretail_app/features/product/presentation/pages/product_edit_page.dart';
import 'package:dtsretail_app/features/product/presentation/providers/product_insights_providers.dart';
import 'package:dtsretail_app/features/product/presentation/providers/product_providers.dart';
import 'package:dtsretail_app/features/purchase_receive/presentation/document_photo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _product = Product(
  companyId: 'BAS', productTypeCode: 'BOOK', productCode: 'P1', productBarcode: '111', productTitle: 'Old title',
  productBrand: '', isEnabled: true, isDiscontinued: false, priceWithGst: 2.2, priceWithoutGst: 2, cost: 1,
  uom: 'PCS', qtyOnHand: 4,
);

final _pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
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

  Widget page({
    required void Function(Map<String, dynamic>) onSave,
    bool canSeeCost = true,
    ProductImageUploader? upload,
    DocumentPhoto? photo,
  }) => ProviderScope(
    overrides: [
      authStateProvider.overrideWith((ref) => _Auth()),
      canViewCostProvider.overrideWith((ref) async => canSeeCost),
      productDetailProvider.overrideWith((ref, args) async => _product),
      if (upload != null) productImageUploaderProvider.overrideWithValue(upload),
      documentPhotoProvider.overrideWithValue((_) async => photo),
      productUpdaterProvider.overrideWithValue(({
        required companyId,
        required productTypeCode,
        required productCode,
        required changes,
        required userId,
      }) async => onSave(changes)),
    ],
    child: const MaterialApp(home: ProductEditPage(companyId: 'BAS', productTypeCode: 'BOOK', productCode: 'P1')),
  );

  Future<void> enter(WidgetTester tester, String key, String text) async {
    await tester.ensureVisible(find.byKey(Key(key)));
    await tester.enterText(find.byKey(Key(key)), text);
  }

  testWidgets('saves only the fields that changed', (tester) async {
    Map<String, dynamic>? sent;
    await tester.pumpWidget(page(onSave: (changes) => sent = changes));
    await tester.pumpAndSettle();

    await enter(tester, 'pages', '253');
    await enter(tester, 'productPriceWgst', '2.50');
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    expect(sent, {'pages': 253, 'productPriceWgst': 2.5});
  });

  testWidgets('shows the margin and hides cost without the permission', (tester) async {
    await tester.pumpWidget(page(onSave: (_) {}));
    await tester.pumpAndSettle();
    expect(find.text('Margin 54.5%'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(page(onSave: (_) {}, canSeeCost: false));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('productCost')), findsNothing);
    expect(find.textContaining('Margin'), findsNothing);
    expect(find.text('Locked'), findsOneWidget);
  });

  testWidgets('uploads a new photo once, even when saving is retried', (tester) async {
    var uploads = 0;
    final sent = <Map<String, dynamic>>[];
    await tester.pumpWidget(
      page(
        photo: (bytes: _pixel, name: 'cover.png'),
        upload: ({required product, required bytes, required fileName}) async {
          uploads++;
          return 'https://img/cover.png';
        },
        onSave: (changes) {
          sent.add(changes);
          if (sent.length == 1) throw const NetworkException('No connection');
        },
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add photo'));
    await tester.pumpAndSettle();
    expect(uploads, 0);

    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(find.text('Could not save: No connection'), findsOneWidget);
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    expect(uploads, 1);
    expect(sent.last, {'prodImage': 'https://img/cover.png'});
  });

  testWidgets('brings a wrong value into view instead of saving', (tester) async {
    var saved = false;
    await tester.pumpWidget(page(onSave: (_) => saved = true));
    await tester.pumpAndSettle();
    await enter(tester, 'pages', '2.5');
    await enter(tester, 'productPriceWgst', '3');
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    expect(saved, isFalse);
    expect(find.text('Whole number only').hitTestable(), findsOneWidget);
  });
}
