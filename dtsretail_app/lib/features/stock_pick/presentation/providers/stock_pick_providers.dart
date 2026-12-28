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

final searchStockPicksUsecaseProvider = Provider(
  (ref) => SearchStockPicksUsecase(ref.watch(stockPickRepositoryProvider)),
);
final getStockPickDetailUsecaseProvider = Provider(
  (ref) => GetStockPickDetailUsecase(ref.watch(stockPickRepositoryProvider)),
);
final createStockPickUsecaseProvider = Provider(
  (ref) => CreateStockPickUsecase(ref.watch(stockPickRepositoryProvider)),
);
final updateStockPickUsecaseProvider = Provider(
  (ref) => UpdateStockPickUsecase(ref.watch(stockPickRepositoryProvider)),
);
final deleteStockPickUsecaseProvider = Provider(
  (ref) => DeleteStockPickUsecase(ref.watch(stockPickRepositoryProvider)),
);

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

/// The picks of a search, latest first, with more pages added by [loadMore].
class StockPickSearchNotifier extends FamilyAsyncNotifier<StockPickSearchResult, StockPickSearchQuery> {
  int _page = 0;
  bool _loadingMore = false;

  /// Tells a page that was asked for before a refresh from the current ones.
  Object? _load;

  @override
  Future<StockPickSearchResult> build(StockPickSearchQuery arg) {
    _page = 0;
    _loadingMore = false;
    _load = Object();
    return _search(0);
  }

  bool get hasMore => _page + 1 < (state.value?.totalPages ?? 0);

  /// Adds the next page. When that fails the list stays, and the next scroll
  /// to the end tries again.
  Future<void> loadMore() async {
    if (_loadingMore || state.isLoading || !hasMore) return;
    _loadingMore = true;
    final load = _load;
    try {
      final next = await _search(_page + 1);
      if (load != _load) return;
      final items = state.requireValue.items;
      // A pick saved since the last page moves the others down by one.
      final shown = {for (final pick in items) pick.stockPickId};
      _page++;
      state = AsyncData(
        StockPickSearchResult(
          items: [...items, ...next.items.where((pick) => !shown.contains(pick.stockPickId))],
          totalElements: next.totalElements,
          totalPages: next.totalPages,
        ),
      );
    } catch (_) {
      // Tried again on the next scroll.
    } finally {
      if (load == _load) _loadingMore = false;
    }
  }

  Future<StockPickSearchResult> _search(int page) => ref.read(searchStockPicksUsecaseProvider)(
    companyId: arg.companyId,
    branchId: arg.branchId,
    status: arg.status,
    warehouse: arg.warehouse,
    page: page,
  );
}

final stockPickSearchProvider =
    AsyncNotifierProvider.family<StockPickSearchNotifier, StockPickSearchResult, StockPickSearchQuery>(
      StockPickSearchNotifier.new,
    );

/// The status tab open on the list. Saving a pick goes back to the first one,
/// All, so the pick is in the list.
final stockPickTabProvider = StateProvider.autoDispose<int>((ref) => 0);

final stockPickDetailProvider =
    FutureProvider.family<StockPick, ({String companyId, String branchId, String stockPickId})>((ref, args) {
      return ref.watch(getStockPickDetailUsecaseProvider)(
        companyId: args.companyId,
        branchId: args.branchId,
        stockPickId: args.stockPickId,
      );
    });
