import 'package:dio/dio.dart';
import '../../../../../core/api/api_call_guard.dart';
import '../../../domain/entities/product.dart';
import '../../models/product_dto.dart';

class ProductRemoteDatasource {
  ProductRemoteDatasource(this._dio);

  final Dio _dio;

  Future<ProductSearchResponseDto> search({
    required String companyId,
    String? searchString,
    int searchKey = 0,
    int page = 0,
    int size = 20,
    String sortBy = 'productCode',
    String sortDirection = 'asc',
  }) {
    return guardApiCall(() async {
      final response = await _dio.get(
        '/inventory/products/search',
        queryParameters: {
          'companyId': companyId,
          if (searchString != null && searchString.isNotEmpty) 'searchString': searchString,
          'searchKey': searchKey,
          'page': page,
          'size': size,
          'sortBy': sortBy,
          'sortDirection': sortDirection,
        },
      );
      return ProductSearchResponseDto.fromJson(response.data as Map<String, dynamic>);
    });
  }

  Future<ProductDto> getDetail({
    required String companyId,
    required String productTypeCode,
    required String productCode,
  }) {
    return guardApiCall(() async {
      final response = await _dio.get('/inventory/products/$companyId/$productTypeCode/$productCode');
      return ProductDto.fromJson(response.data as Map<String, dynamic>);
    });
  }

  /// The server keeps every field that is not sent, so pass only what changed.
  Future<void> update({
    required String companyId,
    required String productTypeCode,
    required String productCode,
    required Map<String, dynamic> changes,
    required String userId,
  }) {
    return guardApiCall(() async {
      await _dio.put(
        '/inventory/products/$companyId/$productTypeCode/$productCode',
        data: {'companyId': companyId, 'productTypeCode': productTypeCode, 'productCode': productCode, ...changes},
        options: Options(headers: {'X-User-Id': userId}),
      );
    });
  }

  /// Stores a photo and returns its address. The product does not use it until
  /// the address is saved as `prodImage`.
  Future<String> uploadImage({required Product product, required List<int> bytes, required String fileName}) {
    return guardApiCall(() async {
      final file = MultipartFile.fromBytes(
        bytes,
        filename: fileName,
        contentType: DioMediaType('image', fileName.toLowerCase().endsWith('.png') ? 'png' : 'jpeg'),
      );
      final response = await _dio.post(
        '/uploads/s3/product-image',
        data: FormData.fromMap({
          'file': file,
          'companyId': product.companyId,
          'productTypeCode': product.productTypeCode,
          'productCode': product.productCode,
        }),
      );
      return (response.data as Map<String, dynamic>)['fileUrl'] as String;
    });
  }
}
