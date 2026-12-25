import '../entities/stock_pick.dart';
import '../entities/stock_pick_line.dart';
import '../repository/stock_pick_repository.dart';

class CreateStockPickUsecase {
  CreateStockPickUsecase(this._repository);

  final StockPickRepository _repository;

  Future<StockPick> call({
    required String companyId,
    required String branchId,
    required String whseCode,
    required List<StockPickLine> lines,
  }) {
    return _repository.create(companyId: companyId, branchId: branchId, whseCode: whseCode, lines: lines);
  }
}
