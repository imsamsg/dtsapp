import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/features/product/data/datasource/remote/product_filter_remote_datasource.dart';
import 'package:dtsretail_app/features/product/domain/entities/product_filter.dart';

class _RecordingAdapter implements HttpClientAdapter {
  _RecordingAdapter(this.body);
  final Object body;
  late RequestOptions request;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? _, Future<void>? __) async {
    request = options;
    return ResponseBody.fromString(jsonEncode(body), 200, headers: {
      'content-type': ['application/json'],
    });
  }

  @override
  void close({bool force = false}) {}
}

(ProductFilterRemoteDatasource, _RecordingAdapter) _datasource(Object body) {
  final adapter = _RecordingAdapter(body);
  return (ProductFilterRemoteDatasource(Dio()..httpClientAdapter = adapter), adapter);
}

const _emptyPage = {'content': <Object>[], 'totalElements': 0, 'totalPages': 0};

void main() {
  test('combines stock, type, keyword and advanced criteria on later pages', () async {
    final (datasource, adapter) = _datasource(_emptyPage);
    await datasource.search(companyId: 'BAS', filter: const ProductFilter(minPrice: 5),
        keyword: 'atlas', productType: 'BOOK', inStock: false, page: 2);
    expect(adapter.request.path, '/inventory/products/catalog-search');
    expect(adapter.request.queryParameters, containsPair('searchString', 'atlas'));
    expect(adapter.request.queryParameters, containsPair('productType', 'BOOK'));
    expect(adapter.request.queryParameters, containsPair('inStock', false));
    expect(adapter.request.queryParameters, containsPair('minPrice', 5));
    expect(adapter.request.queryParameters, containsPair('page', 2));
  });

  test('sends every filled field under the name the server expects', () async {
    final (datasource, adapter) = _datasource(_emptyPage);
    await datasource.search(
      companyId: 'BAS',
      filter: const ProductFilter(
        matchMode: ProductMatchMode.startsWith,
        code: '978',
        title: 'atlas',
        options: {
          ProductFilterField.productType: ProductFilterOption(code: 'BOOK'),
          ProductFilterField.category: ProductFilterOption(code: 'REF'),
          ProductFilterField.publisher: ProductFilterOption(code: 'MER'),
          ProductFilterField.binding: ProductFilterOption(code: 'HB'),
          ProductFilterField.originCurrency: ProductFilterOption(code: 'USD'),
          ProductFilterField.supplier: ProductFilterOption(code: 'S1'),
        },
        nettOnly: true,
        shopifyOnly: true,
        minPrice: 5,
        maxPrice: 20.5,
        status: ProductFilterStatus.archived,
      ),
    );

    expect(adapter.request.path, '/inventory/products/advanced-search');
    expect(adapter.request.queryParameters, {
      'companyId': 'BAS',
      'matchMode': 'STARTS',
      'code': '978',
      'title': 'atlas',
      'productType': 'BOOK',
      'category': 'REF',
      'publisher': 'MER',
      'binding': 'HB',
      'originCurrency': 'USD',
      'supplier': 'S1',
      'priceNett': true,
      'minPrice': 5.0,
      'maxPrice': 20.5,
      'web': 'SHOPIFY',
      'status': 'ARCHIVED',
      'page': 0,
      'size': 20,
      'sortBy': 'productCode',
      'sortDirection': 'asc',
    });
  });

  test('leaves out fields set to Any', () async {
    final (datasource, adapter) = _datasource(_emptyPage);
    await datasource.search(companyId: 'BAS', filter: const ProductFilter());
    expect(adapter.request.queryParameters.keys, [
      'companyId', 'matchMode', 'page', 'size', 'sortBy', 'sortDirection', //
    ]);
  });

  test('reads reference codes, keeping a repeated code once and skipping blanks', () async {
    final (datasource, adapter) = _datasource([
      {'code': 'REF', 'desc': 'Reference'},
      {'code': 'REF', 'desc': 'Reference'},
      {'code': 'ART', 'desc': null},
      {'code': null, 'desc': 'Broken'},
    ]);
    final options = await datasource.options(companyId: 'BAS', field: ProductFilterField.category, text: 'r');

    expect(adapter.request.path, '/reference-codes/productcategory/search');
    expect(adapter.request.queryParameters['search'], 'r');
    expect(options.map((o) => o.label), ['Reference', 'ART']);
  });

  test('reads suppliers from the supplier search', () async {
    final (datasource, adapter) = _datasource({
      'content': [
        {'suppCode': 'HARBOUR', 'suppName': 'Harbour Books'},
      ],
    });
    final options = await datasource.options(companyId: 'BAS', field: ProductFilterField.supplier);

    expect(adapter.request.path, '/suppliers/search');
    expect(options.single.code, 'HARBOUR');
    expect(options.single.label, 'Harbour Books');
  });
}
