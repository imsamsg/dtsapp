import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api/dio_client.dart';
import 'warehouse.dart';
import 'warehouse_dto.dart';
import 'warehouse_remote_datasource.dart';

final warehouseRemoteDatasourceProvider = Provider((ref) => WarehouseRemoteDatasource(ref.watch(dioClientProvider)));

final warehousesProvider = FutureProvider.family<List<Warehouse>, String>((ref, companyId) async {
  final dtos = await ref.watch(warehouseRemoteDatasourceProvider).getAll(companyId: companyId);
  return dtos.map((dto) => dto.toDomain()).toList();
});

typedef StockOnHandLookup =
    Future<double> Function({
      required String companyId,
      required String branchId,
      required String warehouseCode,
      required String productTypeCode,
      required String productCode,
    });

final stockOnHandProvider = Provider<StockOnHandLookup>(
  (ref) => ref.watch(warehouseRemoteDatasourceProvider).getOnHand,
);
