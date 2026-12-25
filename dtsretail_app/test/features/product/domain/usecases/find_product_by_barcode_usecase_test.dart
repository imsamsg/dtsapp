import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/features/product/domain/entities/product.dart';
import 'package:dtsretail_app/features/product/domain/repository/product_repository.dart';
import 'package:dtsretail_app/features/product/domain/usecases/find_product_by_barcode_usecase.dart';

class _FakeProductRepository implements ProductRepository {
  _FakeProductRepository(this.pages);

  final List<List<Product>> pages;
  final searches = <({String? text, int key, int page})>[];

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
    searches.add((text: searchString, key: searchKey, page: page));
    return ProductSearchResult(
      items: page < pages.length ? pages[page] : const [],
      totalElements: pages.expand((p) => p).length,
      totalPages: pages.length,
    );
  }

  @override
  Future<Product> getDetail({required String companyId, required String productTypeCode, required String productCode}) {
    throw UnimplementedError();
  }
}

Product _product(String code, String barcode) => Product(
  companyId: 'BAS',
  productTypeCode: 'BOOK',
  productCode: code,
  productBarcode: barcode,
  productTitle: code,
  productBrand: '',
  isEnabled: true,
  isDiscontinued: false,
  priceWithGst: 1,
  priceWithoutGst: 1,
  cost: 1,
  uom: 'EA',
  qtyOnHand: 1,
);

void main() {
  test('searches by barcode, which is key 2 on the server', () async {
    final repo = _FakeProductRepository([
      [_product('P1', '123')],
    ]);

    final found = await FindProductByBarcodeUsecase(repo)(companyId: 'BAS', barcode: ' 123 ');

    expect(found?.productCode, 'P1');
    expect(repo.searches, [(text: '123', key: 2, page: 0)]);
  });

  test('skips products whose barcode only contains the scanned one', () async {
    final repo = _FakeProductRepository([
      [_product('LONGER', '91234'), _product('EXACT', '123')],
    ]);

    final found = await FindProductByBarcodeUsecase(repo)(companyId: 'BAS', barcode: '123');

    expect(found?.productCode, 'EXACT');
  });

  test('looks past the first page for the exact barcode', () async {
    final repo = _FakeProductRepository([
      [_product('LONGER', '91234')],
      [_product('EXACT', '123')],
    ]);

    final found = await FindProductByBarcodeUsecase(repo)(companyId: 'BAS', barcode: '123');

    expect(found?.productCode, 'EXACT');
  });

  test('returns null when no barcode matches exactly, or the scan is blank', () async {
    final repo = _FakeProductRepository([
      [_product('LONGER', '91234')],
    ]);
    final find = FindProductByBarcodeUsecase(repo);

    expect(await find(companyId: 'BAS', barcode: '123'), isNull);
    expect(await find(companyId: 'BAS', barcode: ' '), isNull);
    expect(repo.searches, hasLength(1));
  });
}
