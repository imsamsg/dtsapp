import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/api/dio_client.dart';
import '../../data/datasource/remote/product_remote_datasource.dart';
import '../../data/repository/product_repository_impl.dart';
import '../../domain/entities/product.dart';
import '../../domain/repository/product_repository.dart';
import '../../domain/usecases/find_product_by_barcode_usecase.dart';
import '../../domain/usecases/get_product_detail_usecase.dart';
import '../../domain/usecases/search_products_usecase.dart';

final productRemoteDatasourceProvider = Provider((ref) => ProductRemoteDatasource(ref.watch(dioClientProvider)));

final productRepositoryProvider = Provider<ProductRepository>((ref) {
  return ProductRepositoryImpl(ref.watch(productRemoteDatasourceProvider));
});

final searchProductsUsecaseProvider = Provider((ref) => SearchProductsUsecase(ref.watch(productRepositoryProvider)));
final findProductByBarcodeUsecaseProvider = Provider((ref) => FindProductByBarcodeUsecase(ref.watch(productRepositoryProvider)));
final getProductDetailUsecaseProvider = Provider((ref) => GetProductDetailUsecase(ref.watch(productRepositoryProvider)));

final productDetailProvider = FutureProvider.family<Product, ({String companyId, String productTypeCode, String productCode})>(
  (ref, args) {
    return ref.watch(getProductDetailUsecaseProvider)(
      companyId: args.companyId,
      productTypeCode: args.productTypeCode,
      productCode: args.productCode,
    );
  },
);

typedef ProductUpdater =
    Future<void> Function({
      required String companyId,
      required String productTypeCode,
      required String productCode,
      required Map<String, dynamic> changes,
      required String userId,
    });

/// Goes up by one after each product save, so that open product searches
/// fetch again and show the new details.
final productSavedProvider = StateProvider<int>((ref) => 0);

/// After a product is saved: its page and every open product search reload.
void productSaved(WidgetRef ref) {
  ref.invalidate(productDetailProvider);
  ref.read(productSavedProvider.notifier).state++;
}

final productUpdaterProvider = Provider<ProductUpdater>((ref) => ref.watch(productRemoteDatasourceProvider).update);

typedef ProductImageUploader =
    Future<String> Function({required Product product, required List<int> bytes, required String fileName});

final productImageUploaderProvider = Provider<ProductImageUploader>(
  (ref) => ref.watch(productRemoteDatasourceProvider).uploadImage,
);
