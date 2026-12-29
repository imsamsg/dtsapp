import '../entities/stock_pick.dart';
import '../entities/stock_pick_line.dart';

abstract interface class StockPickRepository {
  Future<StockPickSearchResult> search({
    required String companyId,
    required String branchId,
    String? status,
    String? warehouse,
    String? search,
    int page,
    int size,
  });

  Future<StockPick> getDetail({required String companyId, required String branchId, required String stockPickId});

  Future<StockPick> create({
    required String companyId,
    required String branchId,
    required String whseCode,
    required List<StockPickLine> lines,
  });

  Future<StockPick> update({
    required String companyId,
    required String branchId,
    required String stockPickId,
    required String whseCode,
    required List<StockPickLine> lines,
  });

  Future<void> delete({required String companyId, required String branchId, required String stockPickId});
}
