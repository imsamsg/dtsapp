import 'package:dio/dio.dart';
import '../../core/api/api_call_guard.dart';
import 'warehouse_dto.dart';

class WarehouseRemoteDatasource {
  WarehouseRemoteDatasource(this._dio);

  final Dio _dio;

  Future<List<WarehouseDto>> getAll({required String companyId}) {
    return guardApiCall(() async {
      final response = await _dio.get('/inventory/warehouses', queryParameters: {'companyId': companyId});
      // Only active warehouses can be chosen. A server that does not say
      // (no activeYN) counts as active.
      return [
        for (final row in (response.data as List).cast<Map<String, dynamic>>())
          if (row['activeYN'] != false) WarehouseDto.fromJson(row),
      ];
    });
  }

  /// Good quantity on hand in one warehouse. A product with no stock row there
  /// has never been stocked, so it counts as zero.
  Future<double> getOnHand({
    required String companyId,
    required String branchId,
    required String warehouseCode,
    required String productTypeCode,
    required String productCode,
  }) {
    return guardApiCall(() async {
      final response = await _dio.get('/inventory/stock-levels', queryParameters: {
        'companyId': companyId,
        'prodType': productTypeCode,
        'prodCode': productCode,
      });
      return (response.data as List)
          .cast<Map<String, dynamic>>()
          .where((row) => row['warehouseCode'] == warehouseCode && row['branchId'] == branchId)
          .fold<double>(0, (sum, row) => sum + ((row['qtyOnHandGood'] as num?) ?? 0));
    });
  }
}
