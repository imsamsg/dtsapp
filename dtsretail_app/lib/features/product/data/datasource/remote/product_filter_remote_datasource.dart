import 'package:dio/dio.dart';
import '../../../../../core/api/api_call_guard.dart';
import '../../../domain/entities/product.dart';
import '../../../domain/entities/product_filter.dart';
import '../../mappers/product_mapper.dart';
import '../../models/product_dto.dart';

class ProductFilterRemoteDatasource {
  ProductFilterRemoteDatasource(this._dio);

  final Dio _dio;

  /// Most options returned per lookup. Longer lists are narrowed by typing.
  static const optionLimit = 50;

  Future<ProductSearchResult> search({
    required String companyId,
    required ProductFilter filter,
    String keyword = '',
    String? productType,
    bool? inStock,
    int page = 0,
    int size = 20,
    String sortBy = 'productCode',
    String sortDirection = 'asc',
  }) {
    return guardApiCall(() async {
      final combined = keyword.isNotEmpty || inStock != null;
      final endpoint = combined ? 'catalog-search' : 'advanced-search';
      final response = await _dio.get(
        '/inventory/products/$endpoint',
        queryParameters: {
          if (keyword.isNotEmpty) 'searchString': keyword,
          if (inStock != null) 'inStock': inStock,
          'companyId': companyId,
          'matchMode': filter.matchMode.apiValue,
          if (filter.code.isNotEmpty) 'code': filter.code,
          if (filter.title.isNotEmpty) 'title': filter.title,
          for (final entry in filter.options.entries) entry.key.name: entry.value.code,
          if (productType != null) 'productType': productType,
          if (filter.nettOnly) 'priceNett': true,
          if (filter.minPrice != null) 'minPrice': filter.minPrice,
          if (filter.maxPrice != null) 'maxPrice': filter.maxPrice,
          if (filter.shopifyOnly) 'web': 'SHOPIFY',
          if (filter.status != null) 'status': filter.status!.apiValue,
          'page': page,
          'size': size,
          'sortBy': sortBy,
          'sortDirection': sortDirection,
        },
      );
      return ProductSearchResponseDto.fromJson(response.data as Map<String, dynamic>).toDomain();
    });
  }

  Future<List<ProductFilterOption>> options({
    required String companyId,
    required ProductFilterField field,
    String text = '',
  }) {
    return guardApiCall(() async {
      if (field == ProductFilterField.supplier) {
        final response = await _dio.get(
          '/suppliers/search',
          queryParameters: {
            'companyId': companyId,
            if (text.isNotEmpty) 'search': text,
            'relevance': true,
            'size': optionLimit,
          },
        );
        return _parse((response.data as Map<String, dynamic>)['content'], code: 'suppCode', description: 'suppName');
      }
      final table = switch (field) {
        ProductFilterField.productType => 'producttype',
        ProductFilterField.category => 'productcategory',
        ProductFilterField.publisher => 'publisher',
        ProductFilterField.binding => 'binding',
        ProductFilterField.language => 'language',
        ProductFilterField.originCurrency => 'currency',
        ProductFilterField.supplier => throw StateError('Handled above'),
      };
      final response = await _dio.get(
        '/reference-codes/$table/search',
        queryParameters: {'companyId': companyId, 'search': text, 'limit': optionLimit},
      );
      return _parse(response.data, code: 'code', description: 'desc');
    });
  }

  /// Categories repeat across product types, so codes are kept once.
  List<ProductFilterOption> _parse(Object? rows, {required String code, required String description}) {
    return {
      for (final row in (rows as List).cast<Map<String, dynamic>>())
        if ((row[code] as String?)?.trim() case final value? when value.isNotEmpty)
          ProductFilterOption(code: value, description: (row[description] as String?)?.trim() ?? ''),
    }.toList();
  }
}
