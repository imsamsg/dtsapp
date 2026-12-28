import '../entities/stock_pick.dart';
import '../repository/stock_pick_repository.dart';

class SearchStockPicksUsecase {
  SearchStockPicksUsecase(this._repository);

  final StockPickRepository _repository;

  Future<StockPickSearchResult> call({
    required String companyId,
    required String branchId,
    String? status,
    String? warehouse,
    int page = 0,
    int size = 20,
  }) {
    return _repository.search(
      companyId: companyId,
      branchId: branchId,
      status: status,
      warehouse: warehouse,
      page: page,
      size: size,
    );
  }
}
