import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/features/stock_pick/domain/entities/stock_pick.dart';
import 'package:dtsretail_app/features/stock_pick/domain/entities/stock_pick_line.dart';
import 'package:dtsretail_app/features/stock_pick/domain/repository/stock_pick_repository.dart';
import 'package:dtsretail_app/features/stock_pick/domain/usecases/search_stock_picks_usecase.dart';

class _FakeStockPickRepository implements StockPickRepository {
  String? capturedStatus;
  String? capturedWarehouse;

  @override
  Future<StockPickSearchResult> search({
    required String companyId,
    required String branchId,
    String? status,
    String? warehouse,
    String? search,
    int page = 0,
    int size = 20,
  }) async {
    capturedStatus = status;
    capturedWarehouse = warehouse;
    return const StockPickSearchResult(items: [], totalElements: 0, totalPages: 0);
  }

  @override
  Future<StockPick> getDetail({required String companyId, required String branchId, required String stockPickId}) {
    throw UnimplementedError();
  }

  @override
  Future<StockPick> create({
    required String companyId,
    required String branchId,
    required String whseCode,
    required List<StockPickLine> lines,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<StockPick> update({
    required String companyId,
    required String branchId,
    required String stockPickId,
    required String whseCode,
    required List<StockPickLine> lines,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<void> delete({required String companyId, required String branchId, required String stockPickId}) {
    throw UnimplementedError();
  }
}

void main() {
  test('SearchStockPicksUsecase defaults status/warehouse to null (no filter)', () async {
    final repo = _FakeStockPickRepository();
    final usecase = SearchStockPicksUsecase(repo);

    await usecase(companyId: 'BAS', branchId: 'BAS1');

    expect(repo.capturedStatus, isNull);
    expect(repo.capturedWarehouse, isNull);
  });

  test('SearchStockPicksUsecase forwards status and warehouse filters', () async {
    final repo = _FakeStockPickRepository();
    final usecase = SearchStockPicksUsecase(repo);

    await usecase(companyId: 'BAS', branchId: 'BAS1', status: 'OPEN', warehouse: 'BBPOS');

    expect(repo.capturedStatus, 'OPEN');
    expect(repo.capturedWarehouse, 'BBPOS');
  });
}
