import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/features/product/domain/entities/product.dart';
import 'package:dtsretail_app/features/product/domain/repository/product_repository.dart';
import 'package:dtsretail_app/features/product/presentation/pages/product_picker_page.dart';
import 'package:dtsretail_app/features/product/presentation/providers/product_providers.dart';
import 'package:dtsretail_app/features/product/presentation/widgets/product_picker_card.dart';

Product _product(String code, {String title = 'Product'}) {
  return Product(
    companyId: 'BAS',
    productTypeCode: 'BOOK',
    productCode: code,
    productBarcode: '999$code',
    productTitle: '$title $code',
    productBrand: 'Acme',
    isEnabled: true,
    isDiscontinued: false,
    priceWithGst: 10,
    priceWithoutGst: 9,
    cost: 5,
    uom: 'EA',
    qtyOnHand: 3,
  );
}

class _FakeProductRepository implements ProductRepository {
  _FakeProductRepository(this._pages);
  final List<List<Product>> _pages;
  String? lastSearchString;
  int? lastSearchKey;

  @override
  Future<ProductSearchResult> search({
    required String companyId,
    String? searchString,
    int searchKey = 0,
    int page = 0,
    int size = 20,
    String sortBy = 'productCode',
    String sortDirection = 'asc',
  }) async {
    lastSearchString = searchString;
    lastSearchKey = searchKey;
    final items = page < _pages.length ? _pages[page] : const <Product>[];
    return ProductSearchResult(items: items, totalElements: _pages.expand((p) => p).length, totalPages: _pages.length);
  }

  @override
  Future<Product> getDetail({required String companyId, required String productTypeCode, required String productCode}) {
    throw UnimplementedError();
  }
}

Widget _buildHarness(ProductRepository repo, void Function(Product) onSelected) {
  return ProviderScope(
    overrides: [productRepositoryProvider.overrideWithValue(repo)],
    child: MaterialApp(
      home: ProductPickerPage(companyId: 'BAS', onProductSelected: onSelected),
    ),
  );
}

void main() {
  testWidgets('shows a placeholder before any search is submitted', (tester) async {
    await tester.pumpWidget(_buildHarness(_FakeProductRepository([[]]), (_) {}));
    await tester.pumpAndSettle();

    expect(find.textContaining('Search by code, barcode, or title'), findsOneWidget);
  });

  testWidgets('typing submits a search after the debounce and shows results', (tester) async {
    final repo = _FakeProductRepository([
      [_product('P001', title: 'Widget')],
    ]);
    await tester.pumpWidget(_buildHarness(repo, (_) {}));

    await tester.enterText(find.byType(TextField), 'widget');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(find.textContaining('Widget P001'), findsOneWidget);
    expect(repo.lastSearchString, 'widget');
  });

  testWidgets('changing the search key re-queries with the new key', (tester) async {
    final repo = _FakeProductRepository([
      [_product('P001')],
    ]);
    await tester.pumpWidget(_buildHarness(repo, (_) {}));

    await tester.enterText(find.byType(TextField), 'abc');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(repo.lastSearchKey, 0);

    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Barcode').last);
    await tester.pumpAndSettle();

    expect(repo.lastSearchKey, 3);
  });

  testWidgets('tapping a card calls onProductSelected and the page stays open', (tester) async {
    final repo = _FakeProductRepository([
      [_product('P001', title: 'Widget')],
    ]);
    final selected = <Product>[];
    await tester.pumpWidget(_buildHarness(repo, selected.add));

    await tester.enterText(find.byType(TextField), 'widget');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(ProductPickerCard));
    await tester.pump();

    expect(selected, hasLength(1));
    expect(selected.single.productCode, 'P001');
    // Still on the picker — the results are still visible, nothing popped.
    expect(find.textContaining('Widget P001'), findsOneWidget);
  });

  testWidgets('the app bar counter increments with each selection', (tester) async {
    final repo = _FakeProductRepository([
      [_product('P001', title: 'Widget')],
    ]);
    await tester.pumpWidget(_buildHarness(repo, (_) {}));

    await tester.enterText(find.byType(TextField), 'widget');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(find.textContaining('added'), findsNothing);

    await tester.tap(find.byType(ProductPickerCard));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2)); // let the SnackBar auto-dismiss

    expect(find.text('1 added'), findsOneWidget);
  });

  testWidgets('shows an empty state when no products match', (tester) async {
    final repo = _FakeProductRepository([[]]);
    await tester.pumpWidget(_buildHarness(repo, (_) {}));

    await tester.enterText(find.byType(TextField), 'nothing');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(find.text('No products found.'), findsOneWidget);
  });
}
