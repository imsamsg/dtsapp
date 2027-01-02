import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/api/dio_client.dart';
import '../../data/datasource/remote/product_filter_remote_datasource.dart';
import '../../domain/entities/product_filter.dart';

final productFilterDatasourceProvider = Provider(
  (ref) => ProductFilterRemoteDatasource(ref.watch(dioClientProvider)),
);

final productFilterOptionsProvider = FutureProvider.autoDispose
    .family<List<ProductFilterOption>, ({String companyId, ProductFilterField field, String text})>((ref, args) {
      return ref
          .watch(productFilterDatasourceProvider)
          .options(companyId: args.companyId, field: args.field, text: args.text);
    });
