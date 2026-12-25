import '../entities/stock_pick.dart';
import '../repository/stock_pick_repository.dart';

class GetStockPickDetailUsecase {
  GetStockPickDetailUsecase(this._repository);

  final StockPickRepository _repository;

  Future<StockPick> call({required String companyId, required String branchId, required String stockPickId}) {
    return _repository.getDetail(companyId: companyId, branchId: branchId, stockPickId: stockPickId);
  }
}
