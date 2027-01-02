import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/product.dart';
import '../../domain/entities/product_filter.dart';
import 'product_filter_providers.dart';
import 'product_providers.dart';

class ProductListQuery {
  const ProductListQuery({
    required this.companyId,
    required this.searchString,
    this.searchKey = 0,
    this.filter,
    this.productType,
    this.inStock,
    this.sortBy = 'productCode',
    this.sortDirection = 'asc',
  });

  final String companyId;
  final String searchString;
  final int searchKey;

  final String? productType;
  final bool? inStock;
  final ProductFilter? filter;
  final String sortBy;
  final String sortDirection;

  @override
  bool operator ==(Object other) =>
      other is ProductListQuery &&
      other.companyId == companyId &&
      other.searchString == searchString &&
      other.searchKey == searchKey &&
      other.productType == productType &&
      other.inStock == inStock &&
      other.filter == filter &&
      other.sortBy == sortBy &&
      other.sortDirection == sortDirection;

  @override
  int get hashCode => Object.hash(companyId, searchString, searchKey, productType, inStock, filter, sortBy, sortDirection);
}

class ProductListState {
  const ProductListState({
    this.items = const [],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.hasMore = true,
    this.error,
    this.page = 0,
    this.totalElements = 0,
  });

  final List<Product> items;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final Object? error;
  final int page;
  final int totalElements;

  /// Note: does not carry [error] through — [error] is only ever set via a
  /// fresh [ProductListState] construction in [ProductListNotifier.refresh],
  /// so any successful copyWith implicitly clears a stale error.
  ProductListState copyWith({
    List<Product>? items,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMore,
    int? page,
  }) {
    return ProductListState(
      items: items ?? this.items,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      page: page ?? this.page,
      totalElements: totalElements,
    );
  }
}

class ProductListNotifier extends StateNotifier<ProductListState> {
  ProductListNotifier(this._ref, this.query) : super(const ProductListState()) {
    refresh();
    // A product was saved elsewhere: fetch the same pages again in place.
    _ref.listen(productSavedProvider, (_, _) => _reload());
  }

  final Ref _ref;
  final ProductListQuery query;
  static const _pageSize = 20;

  Future<void> refresh() async {
    state = const ProductListState(isLoading: true);
    try {
      final result = await _search(page: 0);
      state = ProductListState(items: result.items, hasMore: 1 < result.totalPages, totalElements: result.totalElements);
    } catch (error) {
      state = ProductListState(error: error);
    }
  }

  /// Fetches the pages already shown again, keeping the list on screen (and
  /// where it is scrolled to) until they arrive. A failure keeps the old list.
  Future<void> _reload() async {
    if (state.isLoading || state.error != null) return refresh();
    final pages = state.page;
    try {
      final items = <Product>[];
      var totalPages = 0;
      var total = 0;
      for (var page = 0; page <= pages; page++) {
        final result = await _search(page: page);
        items.addAll(result.items);
        totalPages = result.totalPages;
        total = result.totalElements;
      }
      if (!mounted) return;
      state = ProductListState(items: items, hasMore: pages + 1 < totalPages, page: pages, totalElements: total);
    } catch (_) {
      // The old list stays; the next pull to refresh tries again.
    }
  }

  /// A failed [loadMore] deliberately keeps existing items and does not set
  /// [ProductListState.error] — that field's meaning is "the whole list
  /// failed to load" (drives [AppErrorView] in the page). A load-more
  /// failure instead silently resets [ProductListState.isLoadingMore],
  /// letting the next near-bottom scroll retry.
  Future<void> loadMore() async {
    if (!state.hasMore || state.isLoadingMore || state.isLoading) return;
    final nextPage = state.page + 1;
    state = state.copyWith(isLoadingMore: true);
    try {
      final result = await _search(page: nextPage);
      state = state.copyWith(
        items: [...state.items, ...result.items],
        isLoadingMore: false,
        hasMore: nextPage + 1 < result.totalPages,
        page: nextPage,
      );
    } catch (_) {
      state = state.copyWith(isLoadingMore: false);
    }
  }

  Future<ProductSearchResult> _search({required int page}) {
    if (query.filter != null || query.productType != null || query.inStock != null) {
      return _ref.read(productFilterDatasourceProvider).search(
        companyId: query.companyId,
        filter: query.filter ?? const ProductFilter(),
        keyword: query.searchString,
        productType: query.productType,
        inStock: query.inStock,
        page: page,
        size: _pageSize,
        sortBy: query.sortBy,
        sortDirection: query.sortDirection,
      );
    }
    return _ref.read(searchProductsUsecaseProvider)(
      companyId: query.companyId,
      searchString: query.searchString.isEmpty ? null : query.searchString,
      searchKey: query.searchKey,
      page: page,
      size: _pageSize,
      sortBy: query.sortBy,
      sortDirection: query.sortDirection,
    );
  }
}

final productListProvider = StateNotifierProvider.family<ProductListNotifier, ProductListState, ProductListQuery>(
  (ref, query) => ProductListNotifier(ref, query),
);
