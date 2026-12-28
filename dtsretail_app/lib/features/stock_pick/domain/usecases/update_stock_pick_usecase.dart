import '../entities/stock_pick.dart';
import '../entities/stock_pick_line.dart';
import '../repository/stock_pick_repository.dart';

class UpdateStockPickUsecase {
  UpdateStockPickUsecase(this._repository);

  final StockPickRepository _repository;

  Future<StockPick> call({
    required String companyId,
    required String branchId,
    required String stockPickId,
    required String whseCode,
    required List<StockPickLine> lines,
  }) {
    return _repository.update(
      companyId: companyId,
      branchId: branchId,
      stockPickId: stockPickId,
      whseCode: whseCode,
      lines: lines,
    );
  }
}
