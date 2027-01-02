import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/api/api_call_guard.dart';
import '../../../../core/api/dio_client.dart';

typedef DashboardQuery = ({String companyId, String branchId, String period});
typedef Branch = ({String companyId, String branchId});

/// Sales, receiving and POS figures for a period. Kept as the server's maps:
/// the screen reads a handful of keys and shows a dash for any that are missing.
final dashboardOverviewProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, DashboardQuery>((ref, q) {
  return guardApiCall(() async {
    final response = await ref
        .watch(dioClientProvider)
        .get(
          '/dashboard/overview',
          queryParameters: {'companyId': q.companyId, 'branchId': q.branchId, 'period': q.period},
        );
    return response.data as Map<String, dynamic>;
  });
});

/// Stock value, product and low-stock counts.
final inventorySummaryProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, Branch>((ref, b) {
  return guardApiCall(() async {
    final response = await ref
        .watch(dioClientProvider)
        .get('/inventory/dashboard/summary', queryParameters: {'companyId': b.companyId, 'branchId': b.branchId});
    return response.data as Map<String, dynamic>;
  });
});
