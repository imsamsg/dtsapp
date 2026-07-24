import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/api/dio_client.dart';
import '../../data/datasource/remote/stock_pick_remote_datasource.dart';
import '../../data/repository/stock_pick_repository_impl.dart';
import '../../domain/entities/stock_pick.dart';
import '../../domain/repository/stock_pick_repository.dart';
import '../../domain/usecases/create_stock_pick_usecase.dart';
import '../../domain/usecases/delete_stock_pick_usecase.dart';
import '../../domain/usecases/get_stock_pick_detail_usecase.dart';
import '../../domain/usecases/search_stock_picks_usecase.dart';
import '../../domain/usecases/update_stock_pick_usecase.dart';

final stockPickRemoteDatasourceProvider = Provider((ref) => StockPickRemoteDatasource(ref.watch(dioClientProvider)));

final stockPickRepositoryProvider = Provider<StockPickRepository>((ref) {
  return StockPickRepositoryImpl(ref.watch(stockPickRemoteDatasourceProvider));
});

final searchStockPicksUsecaseProvider = Provider((ref) => SearchStockPicksUsecase(ref.watch(stockPickRepositoryProvider)));
final getStockPickDetailUsecaseProvider = Provider((ref) => GetStockPickDetailUsecase(ref.watch(stockPickRepositoryProvider)));
final createStockPickUsecaseProvider = Provider((ref) => CreateStockPickUsecase(ref.watch(stockPickRepositoryProvider)));
final updateStockPickUsecaseProvider = Provider((ref) => UpdateStockPickUsecase(ref.watch(stockPickRepositoryProvider)));
final deleteStockPickUsecaseProvider = Provider((ref) => DeleteStockPickUsecase(ref.watch(stockPickRepositoryProvider)));

class StockPickSearchQuery {
  const StockPickSearchQuery({required this.companyId, required this.branchId, this.status, this.warehouse});
  final String companyId;
  final String branchId;
  final String? status;
  final String? warehouse;

  @override
  bool operator ==(Object other) =>
      other is StockPickSearchQuery &&
      other.companyId == companyId &&
      other.branchId == branchId &&
      other.status == status &&
      other.warehouse == warehouse;

  @override
  int get hashCode => Object.hash(companyId, branchId, status, warehouse);
}

final stockPickSearchProvider = FutureProvider.family<StockPickSearchResult, StockPickSearchQuery>((ref, query) {
  return ref.watch(searchStockPicksUsecaseProvider)(
    companyId: query.companyId,
    branchId: query.branchId,
    status: query.status,
    warehouse: query.warehouse,
  );
});

final stockPickDetailProvider = FutureProvider.family<StockPick, ({String companyId, String branchId, String stockPickId})>(
  (ref, args) {
    return ref.watch(getStockPickDetailUsecaseProvider)(
      companyId: args.companyId,
      branchId: args.branchId,
      stockPickId: args.stockPickId,
    );
  },
);
