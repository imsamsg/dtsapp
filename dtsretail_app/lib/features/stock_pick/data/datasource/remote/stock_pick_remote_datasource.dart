import 'package:dio/dio.dart';
import '../../../../../core/api/api_call_guard.dart';
import '../../models/stock_pick_dto.dart';

// NOTE: StockPickController returns raw Page<>/DTO JSON directly — NOT
// wrapped in the {success, data, message} ApiResponse envelope that
// StockCountController uses. Verified against
// com.dts.webapi.inventory.controller.StockPickController in dtsapi.
class StockPickRemoteDatasource {
  StockPickRemoteDatasource(this._dio);

  final Dio _dio;

  Future<StockPickSearchResponseDto> search({
    required String companyId,
    required String branchId,
    String? status,
    String? warehouse,
    String? search,
    int page = 0,
    int size = 20,
  }) {
    return guardApiCall(() async {
      final response = await _dio.get('/inventory/stock-picks/search', queryParameters: {
        'companyId': companyId,
        'branchId': branchId,
        if (status != null) 'status': status,
        if (warehouse != null) 'warehouse': warehouse,
        // Part of the document number.
        if (search != null && search.isNotEmpty) ...{'searchBy': 1, 'search': search},
        'sortBy': 'stockPickDate',
        'sortDirection': 'desc',
        'page': page,
        'size': size,
      });
      return StockPickSearchResponseDto.fromJson(response.data as Map<String, dynamic>);
    });
  }

  Future<StockPickDto> getDetail({required String companyId, required String branchId, required String stockPickId}) {
    return guardApiCall(() async {
      final response = await _dio.get('/inventory/stock-picks/$companyId/$branchId/$stockPickId');
      return StockPickDto.fromJson(response.data as Map<String, dynamic>);
    });
  }

  Future<StockPickDto> create(StockPickDto dto) {
    return guardApiCall(() async {
      final response = await _dio.post('/inventory/stock-picks', data: dto.toJson());
      return StockPickDto.fromJson(response.data as Map<String, dynamic>);
    });
  }

  Future<StockPickDto> update(
    StockPickDto dto, {
    required String companyId,
    required String branchId,
    required String stockPickId,
  }) {
    return guardApiCall(() async {
      final response = await _dio.put('/inventory/stock-picks/$companyId/$branchId/$stockPickId', data: dto.toJson());
      return StockPickDto.fromJson(response.data as Map<String, dynamic>);
    });
  }

  Future<void> delete({required String companyId, required String branchId, required String stockPickId}) {
    return guardApiCall(() async {
      await _dio.delete('/inventory/stock-picks/$companyId/$branchId/$stockPickId');
    });
  }

  /// Deletes the first line of the product. Deletes the whole pick when it is
  /// the only line.
  Future<void> deleteLine({
    required String companyId,
    required String branchId,
    required String stockPickId,
    required String prodTypeCode,
    required String productCode,
  }) {
    return guardApiCall(() async {
      await _dio.post(
        '/inventory/stock-picks/delete-terminal-item',
        queryParameters: {
          'companyId': companyId,
          'branchId': branchId,
          'stockPickId': stockPickId,
          'prodTypeCode': prodTypeCode,
          'productCode': productCode,
        },
      );
    });
  }
}
