import 'dart:convert';
import 'package:dtsretail_app/core/api/api_exception.dart';
import 'package:dtsretail_app/core/services/photo_picker.dart';
import 'package:dtsretail_app/features/authentication/domain/entities/auth_session.dart';
import 'package:dtsretail_app/features/authentication/presentation/providers/auth_providers.dart';
import 'package:dtsretail_app/features/product/data/models/product_dto.dart';
import 'package:dtsretail_app/features/product/domain/entities/product.dart';
import 'package:dtsretail_app/features/product/presentation/pages/product_edit_page.dart';
import 'package:dtsretail_app/features/product/presentation/providers/product_insights_providers.dart';
import 'package:dtsretail_app/features/product/presentation/providers/product_providers.dart';
import 'package:dtsretail_app/features/product/domain/entities/product_filter.dart';
import 'package:dtsretail_app/features/product/presentation/providers/product_filter_providers.dart';
import 'package:dtsretail_app/features/product/presentation/widgets/product_section.dart';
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
    PickedPhoto? photo,
    double? gstRate = 10,
    ProductSection? section,
    Product product = _product,
  }) => ProviderScope(
    overrides: [
      authStateProvider.overrideWith((ref) => _Auth()),
      canViewCostProvider.overrideWith((ref) async => canSeeCost),
      gstRateProvider.overrideWith((ref, companyId) async => gstRate),
      productFilterOptionsProvider.overrideWith(
        (ref, args) async => [ProductFilterOption(code: 'X', description: '${args.field.label} X')],
      ),
      codeDescriptionProvider.overrideWith((ref, args) async => null),
      productDetailProvider.overrideWith((ref, args) async => _product),
      if (upload != null) productImageUploaderProvider.overrideWithValue(upload),
      photoPickerProvider.overrideWithValue((_, _, {required maxSide, required quality}) async => photo),
      productUpdaterProvider.overrideWithValue(({
        required companyId,
        required productTypeCode,
        required productCode,
        required changes,
        required userId,
      }) async => onSave(changes)),
    ],
    child: MaterialApp(
      home: section == null
          ? const ProductEditPage(companyId: 'BAS', productTypeCode: 'BOOK', productCode: 'P1')
          : Scaffold(
              body: EditSectionButton(section: section, product: product),
            ),
    ),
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

    expect(sent, {'pages': 253, 'productPriceWgst': 2.5, 'productPriceWogst': 2.27});
  });

  testWidgets('works out the price without GST and restores the saved one', (tester) async {
    await tester.pumpWidget(page(onSave: (_) {}));
    await tester.pumpAndSettle();
    TextField excluding() => tester.widget(
      find.descendant(of: find.byKey(const Key('productPriceWogst')), matching: find.byType(TextField)),
    );
    expect(find.text('Auto, GST 10%'), findsOneWidget);
    expect(excluding().readOnly, isTrue);

    await enter(tester, 'productPriceWgst', '11');
    expect(excluding().controller!.text, '10.00');
    await enter(tester, 'productPriceWgst', '2.2');
    expect(excluding().controller!.text, '2.00');
  });

  testWidgets('leaves the price without GST to type when the rate is unknown', (tester) async {
    Map<String, dynamic>? sent;
    await tester.pumpWidget(page(onSave: (changes) => sent = changes, gstRate: null));
    await tester.pumpAndSettle();
    await enter(tester, 'productPriceWgst', '11');
    await enter(tester, 'productPriceWogst', '9.5');
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(sent, {'productPriceWgst': 11.0, 'productPriceWogst': 9.5});
  });

  testWidgets('marks a product as nett', (tester) async {
    Map<String, dynamic>? sent;
    await tester.pumpWidget(page(onSave: (changes) => sent = changes));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('productPriceNettYN')));
    await tester.tap(find.byKey(const Key('productPriceNettYN')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(sent, {'productPriceNettYN': true});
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
    await tester.tap(find.text('Gallery'));
    await tester.pumpAndSettle();
    expect(uploads, 0);
    expect(find.text('Undo new picture'), findsOneWidget);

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

  testWidgets('a section edits only its own fields', (tester) async {
    Map<String, dynamic>? sent;
    // No price without GST yet: the pricing section would fill it in.
    const product = Product(
      companyId: 'BAS', productTypeCode: 'BOOK', productCode: 'P1', productBarcode: '111', productTitle: 'Title',
      productBrand: '', isEnabled: true, isDiscontinued: false, priceWithGst: 2.2, priceWithoutGst: 0, cost: 1,
      uom: 'PCS', qtyOnHand: 4,
    );
    await tester.pumpWidget(
      page(onSave: (changes) => sent = changes, section: ProductSection.details, product: product),
    );
    await tester.tap(find.byTooltip('Edit main info'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('productPriceWgst')), findsNothing);
    expect(find.byKey(const Key('pages')), findsNothing);

    await tester.tap(find.byKey(const Key('languageCode')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Language X'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('productPubDate')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Discontinued'));
    await tester.tap(find.text('Discontinued'));
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    final today = DateTime.now();
    expect(sent, {
      'languageCode': 'X',
      'productPubDate': today.toIso8601String().substring(0, 10),
      'publishMonth': today.month,
      'publishYear': today.year,
      'discountinueYN': true,
    });
    expect(find.text('Save changes'), findsNothing);
  });
}
