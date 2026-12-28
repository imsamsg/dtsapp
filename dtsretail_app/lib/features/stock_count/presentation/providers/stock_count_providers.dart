import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/api/dio_client.dart';
import '../../data/datasource/remote/stock_count_remote_datasource.dart';
import '../../data/repository/stock_count_repository_impl.dart';
import '../../domain/entities/stock_count.dart';
import '../../domain/repository/stock_count_repository.dart';
import '../../domain/usecases/create_stock_count_usecase.dart';
import '../../domain/usecases/get_stock_count_detail_usecase.dart';
import '../../domain/usecases/search_stock_counts_usecase.dart';
import '../../domain/usecases/update_stock_count_usecase.dart';

final stockCountRemoteDatasourceProvider = Provider((ref) => StockCountRemoteDatasource(ref.watch(dioClientProvider)));

final stockCountRepositoryProvider = Provider<StockCountRepository>((ref) {
  return StockCountRepositoryImpl(ref.watch(stockCountRemoteDatasourceProvider));
});

final searchStockCountsUsecaseProvider = Provider(
  (ref) => SearchStockCountsUsecase(ref.watch(stockCountRepositoryProvider)),
);
final getStockCountDetailUsecaseProvider = Provider(
  (ref) => GetStockCountDetailUsecase(ref.watch(stockCountRepositoryProvider)),
);
final createStockCountUsecaseProvider = Provider(
  (ref) => CreateStockCountUsecase(ref.watch(stockCountRepositoryProvider)),
);
final updateStockCountUsecaseProvider = Provider(
  (ref) => UpdateStockCountUsecase(ref.watch(stockCountRepositoryProvider)),
);

class StockCountSearchQuery {
  const StockCountSearchQuery({required this.companyId, required this.branchId, this.status, this.warehouse});
  final String companyId;
  final String branchId;
  final String? status;
  final String? warehouse;

  @override
  bool operator ==(Object other) =>
      other is StockCountSearchQuery &&
      other.companyId == companyId &&
      other.branchId == branchId &&
      other.status == status &&
      other.warehouse == warehouse;

  @override
  int get hashCode => Object.hash(companyId, branchId, status, warehouse);
}

/// The counts of a search, latest first, with more pages added by [loadMore].
class StockCountSearchNotifier extends FamilyAsyncNotifier<StockCountSearchResult, StockCountSearchQuery> {
  int _page = 0;
  bool _loadingMore = false;

  /// Tells a page that was asked for before a refresh from the current ones.
  Object? _load;

  @override
  Future<StockCountSearchResult> build(StockCountSearchQuery arg) {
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
      // A count saved since the last page moves the others down by one.
      final shown = {for (final count in items) count.stockcntId};
      _page++;
      state = AsyncData(
        StockCountSearchResult(
          items: [...items, ...next.items.where((count) => !shown.contains(count.stockcntId))],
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

  Future<StockCountSearchResult> _search(int page) => ref.read(searchStockCountsUsecaseProvider)(
    companyId: arg.companyId,
    branchId: arg.branchId,
    status: arg.status,
    warehouse: arg.warehouse,
    page: page,
  );
}

final stockCountSearchProvider =
    AsyncNotifierProvider.family<StockCountSearchNotifier, StockCountSearchResult, StockCountSearchQuery>(
      StockCountSearchNotifier.new,
    );

/// The status tab open on the list. Saving a count goes back to the first one,
/// All, so the count is in the list.
final stockCountTabProvider = StateProvider.autoDispose<int>((ref) => 0);

final stockCountDetailProvider =
    FutureProvider.family<StockCount, ({String companyId, String branchId, String stockcntId})>((ref, args) {
      return ref.watch(getStockCountDetailUsecaseProvider)(
        companyId: args.companyId,
        branchId: args.branchId,
        stockcntId: args.stockcntId,
      );
    });
