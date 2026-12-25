import '../entities/product.dart';
import '../product_search_key.dart';
import '../repository/product_repository.dart';

/// Finds the product whose barcode is exactly the scanned one, or null.
class FindProductByBarcodeUsecase {
  FindProductByBarcodeUsecase(this._repository);

  final ProductRepository _repository;

  Future<Product?> call({required String companyId, required String barcode}) async {
    final wanted = barcode.trim();
    if (wanted.isEmpty) return null;
    // The server also returns barcodes that only contain the scanned one.
    for (var page = 0; ; page++) {
      final result = await _repository.search(
        companyId: companyId,
        searchString: wanted,
        searchKey: ProductSearchKey.barcode,
        page: page,
        size: 50,
      );
      for (final product in result.items) {
        if (product.productBarcode.trim() == wanted) return product;
      }
      if (result.items.isEmpty || page + 1 >= result.totalPages) return null;
    }
  }
}
