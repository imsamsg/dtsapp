import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api/api_call_guard.dart';
import '../../../core/api/dio_client.dart';
import '../domain/receive_models.dart';
import '../domain/scan_matching.dart';

typedef SupplierBacklog = ({String code, String name, int poCount, int pendingQty});

/// Currency and tax code of one purchase order.
typedef PoTerms = ({String currCode, double exchRate, String? gstCode});

class ReceiveRepository {
  ReceiveRepository(this._dio);

  final Dio _dio;

  Future<List<SupplierBacklog>> suppliers(String companyId, String branchId) {
    return guardApiCall(() async {
      final response = await _dio.get('/purchase/orders/outstanding-suppliers',
          queryParameters: {'companyId': companyId, 'branchId': branchId});
      return [
        for (final row in (response.data as List).cast<Map<String, dynamic>>())
          (
            code: row['suppCode'] as String,
            name: (row['suppName'] as String?) ?? row['suppCode'] as String,
            poCount: ((row['poCount'] as num?) ?? 0).toInt(),
            pendingQty: ((row['totalPendingQty'] as num?) ?? 0).toInt(),
          ),
      ];
    });
  }

  Future<List<PoLine>> outstandingLines(String companyId, String branchId, String suppCode) {
    return guardApiCall(() async {
      final response = await _dio.get('/purchase/orders/outstanding-lines',
          queryParameters: {'companyId': companyId, 'branchId': branchId, 'suppCode': suppCode});
      return (response.data as List).cast<Map<String, dynamic>>().map(PoLine.fromJson).toList();
    });
  }

  Future<PoTerms> terms(String companyId, String branchId, String docNo, String subDocNo) {
    return guardApiCall(() async {
      final response = await _dio.get('/purchase/orders/$companyId/$branchId/$docNo/$subDocNo');
      final po = response.data as Map<String, dynamic>;
      final rate = (po['exchRate'] as num?)?.toDouble() ?? 0;
      return (
        currCode: (po['currCode'] as String?) ?? '',
        exchRate: rate > 0 ? rate : 1.0,
        gstCode: po['gstCode'] as String?,
      );
    });
  }

  /// Returns the new receive number.
  Future<String> create(Map<String, dynamic> payload, String userId) {
    return guardApiCall(() async {
      final response = await _dio.post('/purchase/receives', data: payload, options: Options(headers: {'X-User-Id': userId}));
      return ((response.data as Map<String, dynamic>)['data'] as Map<String, dynamic>)['poReceiveId'] as String;
    });
  }

  Future<void> approve(String companyId, String branchId, String id, String userId) =>
      _action('$companyId/$branchId/$id/approve', userId);

  Future<void> updateStock(String companyId, String branchId, String id, String userId) =>
      _action('$companyId/$branchId/$id/update-stock', userId);

  /// Lines read from a photo of a supplier document. Nothing is saved.
  Future<List<ScannedLine>> scanDocument(List<int> bytes, String fileName) {
    return guardApiCall(() async {
      final file = MultipartFile.fromBytes(bytes,
          filename: fileName,
          contentType: DioMediaType('image', fileName.toLowerCase().endsWith('.png') ? 'png' : 'jpeg'));
      final response = await _dio.post('/purchase/receives/scan-document', data: FormData.fromMap({'file': file}));
      return (response.data as List).cast<Map<String, dynamic>>().map(ScannedLine.fromJson).toList();
    });
  }

  /// Creates a catalogue product under the next free code for this month.
  Future<String> createProduct(Map<String, dynamic> product, String userId) {
    return guardApiCall(() async {
      final next = await _dio.get('/inventory/products/next-code',
          queryParameters: {'companyId': product['companyId']});
      final code = (next.data as Map<String, dynamic>)['code'] as String;
      await _dio.post('/inventory/products/create',
          data: {...product, 'productCode': code}, options: Options(headers: {'X-User-Id': userId}));
      return code;
    });
  }

  Future<void> _action(String path, String userId) {
    return guardApiCall(() async {
      await _dio.post('/purchase/receives/$path', options: Options(headers: {'X-User-Id': userId}));
    });
  }
}

final receiveRepositoryProvider = Provider((ref) => ReceiveRepository(ref.watch(dioClientProvider)));

final suppliersToReceiveProvider = FutureProvider.autoDispose
    .family<List<SupplierBacklog>, ({String companyId, String branchId})>(
      (ref, b) => ref.watch(receiveRepositoryProvider).suppliers(b.companyId, b.branchId),
    );

final outstandingLinesProvider = FutureProvider.autoDispose
    .family<List<PoLine>, ({String companyId, String branchId, String suppCode})>(
      (ref, q) => ref.watch(receiveRepositoryProvider).outstandingLines(q.companyId, q.branchId, q.suppCode),
    );
