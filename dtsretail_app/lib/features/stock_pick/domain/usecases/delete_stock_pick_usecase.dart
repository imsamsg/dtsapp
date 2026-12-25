import '../repository/stock_pick_repository.dart';

class DeleteStockPickUsecase {
  DeleteStockPickUsecase(this._repository);

  final StockPickRepository _repository;

  Future<void> call({required String companyId, required String branchId, required String stockPickId}) {
    return _repository.delete(companyId: companyId, branchId: branchId, stockPickId: stockPickId);
  }
}
