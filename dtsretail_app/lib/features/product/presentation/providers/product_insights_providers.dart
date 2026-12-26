import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/api/dio_client.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../data/datasource/remote/product_insights_remote_datasource.dart';
import '../../domain/entities/product_insights.dart';

typedef ProductKey = ({String companyId, String productTypeCode, String productCode});

final productInsightsDatasourceProvider = Provider(
  (ref) => ProductInsightsRemoteDatasource(ref.watch(dioClientProvider)),
);

/// Whether the signed-in user may see cost and supplier prices. Checked again
/// each time a product is opened, since an administrator can change it.
final canViewCostProvider = FutureProvider.autoDispose<bool>((ref) async {
  if (ref.watch(authStateProvider) is! AuthAuthenticated) return false;
  return ref.watch(productInsightsDatasourceProvider).canViewCost();
});

final gstRateProvider = FutureProvider.autoDispose.family<double?, String>(
  (ref, companyId) => ref.watch(productInsightsDatasourceProvider).gstRate(companyId),
);

final productStockProvider = FutureProvider.autoDispose.family<StockOverview, ProductKey>(
  (ref, key) => ref
      .watch(productInsightsDatasourceProvider)
      .stock(companyId: key.companyId, productTypeCode: key.productTypeCode, productCode: key.productCode),
);

final productSuppliersProvider = FutureProvider.autoDispose.family<List<SupplierPrice>, ProductKey>(
  (ref, key) => ref
      .watch(productInsightsDatasourceProvider)
      .suppliers(companyId: key.companyId, productTypeCode: key.productTypeCode, productCode: key.productCode),
);

final productMovementsProvider = FutureProvider.autoDispose
    .family<List<StockMovement>, ({ProductKey product, String? warehouse})>(
      (ref, args) => ref
          .watch(productInsightsDatasourceProvider)
          .movements(
            companyId: args.product.companyId,
            productTypeCode: args.product.productTypeCode,
            productCode: args.product.productCode,
            warehouseCode: args.warehouse,
          ),
    );

final codeDescriptionProvider = FutureProvider.autoDispose
    .family<String?, ({String companyId, String table, String code})>(
      (ref, args) => ref
          .watch(productInsightsDatasourceProvider)
          .codeDescription(companyId: args.companyId, table: args.table, code: args.code),
    );
