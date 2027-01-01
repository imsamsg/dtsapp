import 'package:dio/dio.dart';
import '../../../core/api/api_call_guard.dart';
import '../../../core/api/api_exception.dart';
import '../domain/stock_adjustment.dart';

class StockAdjustmentApi {
  StockAdjustmentApi(this._dio);

  final Dio _dio;

  static const _path = '/inventory/stock-adjustments';

  /// The reasons, and what the warehouse holds of the product.
  Future<AdjustmentContext> context({
    required String companyId,
    required String warehouseCode,
    required String productCode,
    required String productTypeCode,
  }) => guardApiCall(() async {
    final response = await _dio.get(
      '$_path/context',
      queryParameters: {
        'companyId': companyId,
        'warehouseCode': warehouseCode,
        'productCode': productCode,
        'productTypeCode': productTypeCode,
      },
    );
    return AdjustmentContext.fromJson(response.data as Map<String, dynamic>);
  });

  /// The drafts that already have the product.
  Future<List<AdjustmentDraft>> drafts({
    required String companyId,
    required String branchId,
    required String productCode,
    required String productTypeCode,
  }) => guardApiCall(() async {
    final response = await _dio.get(
      '$_path/drafts',
      queryParameters: {
        'companyId': companyId,
        'branchId': branchId,
        'productCode': productCode,
        'productTypeCode': productTypeCode,
      },
    );
    return [for (final draft in response.data as List) AdjustmentDraft.fromJson(draft as Map<String, dynamic>)];
  });

  Future<AdjustmentResult> create(AdjustmentRequest request) =>
      _saved(() => _dio.post(_path, data: request.toJson()));

  Future<AdjustmentResult> update(String docNo, AdjustmentRequest request) => _saved(
    () => _dio.put(
      '$_path/$docNo',
      queryParameters: {'companyId': request.companyId, 'branchId': request.branchId},
      data: request.toJson(),
    ),
  );

  Future<AdjustmentResult> approve(String docNo, {required String companyId, required String branchId}) => _saved(
    () => _dio.post('$_path/$docNo/approve', queryParameters: {'companyId': companyId, 'branchId': branchId}),
  );

  Future<void> delete(String docNo, {required String companyId, required String branchId}) => _guard(() async {
    await _dio.delete('$_path/$docNo', queryParameters: {'companyId': companyId, 'branchId': branchId});
  });

  Future<AdjustmentResult> _saved(Future<Response<dynamic>> Function() call) =>
      _guard(() async => AdjustmentResult.fromJson((await call()).data as Map<String, dynamic>));

  /// A 409 means someone else has moved the draft on; say so with the status
  /// when the server gives no words of its own.
  Future<T> _guard<T>(Future<T> Function() call) => guardApiCall(() async {
    try {
      return await call();
    } on DioException catch (error) {
      if (error.response?.statusCode != 409) rethrow;
      final data = error.response?.data;
      final message = data is Map ? (data['message'] ?? data['detail'] ?? data['error']) : null;
      throw ApiValidationException(
        message is String && message != 'Conflict'
            ? message
            : 'This adjustment is no longer a draft (409). Open Quick Add again.',
      );
    }
  });
}
