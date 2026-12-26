import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/services/barcode_scanner_service.dart';
import '../../../../core/storage/recent_searches_storage.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../../shared/widgets/app_page_scaffold.dart';
import '../../../../shared/widgets/empty_results_view.dart';
import '../../../../shared/widgets/panel_columns.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../domain/entities/product.dart';
import '../../domain/entities/product_filter.dart';
import '../providers/product_list_notifier.dart';
import '../widgets/product_card.dart';

class ProductListPage extends ConsumerStatefulWidget {
  const ProductListPage({super.key, this.initialSearch});

  final String? initialSearch;

  @override
  ConsumerState<ProductListPage> createState() => _ProductListPageState();
}

class _SortOption {
  const _SortOption(this.label, this.sortBy, this.sortDirection);
  final String label;
  final String sortBy;
  final String sortDirection;
}

class _ProductListPageState extends ConsumerState<ProductListPage> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  String _submittedQuery = '';
  ProductFilter? _filter;
  String _sortBy = 'productCode';
  String _sortDirection = 'asc';
  Timer? _debounce;

  static const _sortOptions = [
    _SortOption('Code A-Z', 'productCode', 'asc'),
    _SortOption('Title A-Z', 'productTitle', 'asc'),
    _SortOption('Title Z-A', 'productTitle', 'desc'),
    _SortOption('Price Low-High', 'productPriceWgst', 'asc'),
    _SortOption('Price High-Low', 'productPriceWgst', 'desc'),
  ];

  @override
  void initState() {
    super.initState();
    final initial = widget.initialSearch?.trim();
    if (initial != null && initial.isNotEmpty) {
      _searchController.text = initial;
      _submittedQuery = initial;
    }
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  bool get _hasSearch => _submittedQuery.isNotEmpty || _filter != null;

  void _onScroll() {
    if (!_hasSearch) return;
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 300) {
      final companyId = _companyId();
      if (companyId != null) {
        ref.read(productListProvider(_query(companyId)).notifier).loadMore();
      }
    }
  }

  String? _companyId() {
    final authState = ref.read(authStateProvider);
    return authState is AuthAuthenticated ? authState.session.companyId : null;
  }

  ProductListQuery _query(String companyId) {
    return ProductListQuery(
      companyId: companyId,
      searchString: _submittedQuery,
      filter: _filter,
      sortBy: _sortBy,
      sortDirection: _sortDirection,
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    final companyId = authState is AuthAuthenticated ? authState.session.companyId : null;

    // Filter choices such as suppliers belong to one company.
    ref.listen(authStateProvider, (previous, next) {
      if (_filter != null && next is AuthAuthenticated && previous is AuthAuthenticated) {
        if (next.session.companyId != previous.session.companyId) _applyFilter(null);
      }
    });

    return AppPageScaffold(
      currentPath: '/products',
      eyebrow: 'Catalogue',
      title: 'Products',
      trailing: [
        AppHeaderAction(icon: Icons.qr_code_scanner_rounded, label: 'Scan', onPressed: () => _scanAndSearch(companyId)),
      ],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Row(
              children: [
                Expanded(
                  child: AppSearchField(
                    controller: _searchController,
                    hint: 'Search products or SKU',
                    onChanged: (value) => _onSearchChanged(value, companyId),
                    onSubmitted: (value) => _submitSearch(value, companyId),
                    onScan: () => _scanAndSearch(companyId),
                  ),
                ),
                const SizedBox(width: 10),
                _filterButton(),
              ],
            ),
          ),
          if (_filter != null && _filter!.active.isNotEmpty) _activeFilters(_filter!),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: _hasSearch && companyId != null
                ? _resultsHeader(companyId)
                : const SectionHeading('Recent searches'),
          ),
          Expanded(child: _buildResultsOrRecent(companyId)),
        ],
      ),
    );
  }

  Future<void> _openFilters() async {
    // Carry typed words over as the title, so opening the page keeps them.
    final typed = _submittedQuery.contains(RegExp('[a-zA-Z]')) ? _submittedQuery : '';
    final filter = await context.push<ProductFilter>('/products/filter', extra: _filter ?? ProductFilter(title: typed));
    if (filter != null && mounted) _applyFilter(filter);
  }

  void _applyFilter(ProductFilter? filter) {
    _debounce?.cancel();
    _searchController.clear();
    setState(() {
      _submittedQuery = '';
      _filter = filter;
    });
  }

  Widget _filterButton() {
    final t = context.tokens;
    final count = _filter?.active.length ?? 0;
    return Badge(
      isLabelVisible: count > 0,
      label: Text('$count'),
      backgroundColor: t.fill,
      child: SizedBox(
        width: 50,
        height: 50,
        child: IconButton(
          tooltip: 'Filters',
          onPressed: _openFilters,
          style: IconButton.styleFrom(
            backgroundColor: t.tint,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.control)),
          ),
          icon: Icon(Icons.tune_rounded, color: t.primary),
        ),
      ),
    );
  }

  Widget _resultsHeader(String companyId) {
    final t = context.tokens;
    final state = ref.watch(productListProvider(_query(companyId)));
    final total = state.totalElements;
    final sort = _sortOptions.firstWhere((o) => o.sortBy == _sortBy && o.sortDirection == _sortDirection);
    return Row(
      children: [
        Expanded(
          child: Text(
            state.isLoading || state.error != null ? 'Results' : '$total ${total == 1 ? 'product' : 'products'}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        PopupMenuButton<_SortOption>(
          tooltip: 'Sort',
          initialValue: sort,
          onSelected: (option) => setState(() {
            _sortBy = option.sortBy;
            _sortDirection = option.sortDirection;
          }),
          itemBuilder: (context) => [
            for (final option in _sortOptions) PopupMenuItem(value: option, child: Text(option.label)),
          ],
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.swap_vert_rounded, size: 18, color: t.primary),
                const SizedBox(width: 4),
                Text(
                  sort.label,
                  style: TextStyle(color: t.primary, fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _activeFilters(ProductFilter filter) {
    final t = context.tokens;
    return SizedBox(
      height: 48,
      child: ListView(
        key: const Key('active-filters'),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        children: [
          for (final entry in filter.active)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: InputChip(
                label: Text(entry.label),
                labelStyle: TextStyle(color: t.primary, fontSize: 13, fontWeight: FontWeight.w600),
                backgroundColor: t.tint,
                side: BorderSide.none,
                shape: const StadiumBorder(),
                deleteIcon: Icon(Icons.close_rounded, size: 18, color: t.primary),
                deleteButtonTooltipMessage: 'Remove filter',
                // Removing the last one returns to the start, not to every product.
                onDeleted: () => _applyFilter(entry.without.active.isEmpty ? null : entry.without),
              ),
            ),
          if (filter.active.length > 1) TextButton(onPressed: () => _applyFilter(null), child: const Text('Clear all')),
        ],
      ),
    );
  }

  Widget _buildResultsOrRecent(String? companyId) {
    if (companyId == null) return const SizedBox.shrink();

    if (!_hasSearch) {
      final recentAsync = ref.watch(recentSearchesStorageProvider);
      return recentAsync.when(
        data: (storage) => FutureBuilder<List<String>>(
          future: storage.read('product'),
          builder: (context, snapshot) {
            final terms = snapshot.data ?? const [];
            if (terms.isEmpty) {
              return const EmptyResultsView(
                icon: Icons.search_rounded,
                title: 'Find a product',
                message: 'Search by SKU or title, scan a barcode, or use filters.',
              );
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              children: [
                AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: Column(
                    children: [
                      for (final term in terms)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.history_rounded, color: context.tokens.muted),
                          title: Text(term, style: const TextStyle(fontWeight: FontWeight.w600)),
                          onTap: () {
                            _searchController.text = term;
                            _submitSearch(term, companyId);
                          },
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
        loading: () => const SizedBox.shrink(),
        error: (_, __) => const SizedBox.shrink(),
      );
    }

    final query = _query(companyId);
    final state = ref.watch(productListProvider(query));

    if (state.error != null) {
      return AppErrorView(
        title: "Couldn't load products",
        message: state.error is ApiException
            ? (state.error as ApiException).message
            : 'Unable to load products. Please try again.',
        onRetry: () => ref.read(productListProvider(query).notifier).refresh(),
      );
    }

    if (state.isLoading) {
      return ListView.separated(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        itemCount: 5,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, __) => const ProductCardSkeleton(),
      );
    }

    if (state.items.isEmpty) {
      return EmptyResultsView(
        icon: Icons.search_off_rounded,
        title: 'No products found',
        message: _filter == null ? 'Try another word, or use filters.' : 'Try removing or changing a filter.',
        actions: [
          TintedButton(
            label: _filter == null ? 'Use filters' : 'Change filters',
            icon: Icons.tune_rounded,
            onPressed: _openFilters,
          ),
        ],
      );
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(productListProvider(query).notifier).refresh(),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth < PanelColumns.twoColumnWidth ? 1 : 2;
          final rows = (state.items.length / columns).ceil();
          return ListView.separated(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            itemCount: rows + (state.isLoadingMore ? 1 : 0),
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              if (index >= rows) {
                return const Center(
                  child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()),
                );
              }
              if (columns == 1) return _card(state.items[index]);
              final second = index * 2 + 1;
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: _card(state.items[index * 2])),
                    const SizedBox(width: 12),
                    Expanded(child: second < state.items.length ? _card(state.items[second]) : const SizedBox.shrink()),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _card(Product product) => ProductCard(
    product: product,
    onTap: () => context.push('/products/${product.companyId}/${product.productTypeCode}/${product.productCode}'),
  );

  void _onSearchChanged(String value, String? companyId) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () => _submitSearch(value, companyId));
  }

  void _submitSearch(String value, String? companyId) {
    _debounce?.cancel();
    if (companyId == null) return;
    final text = value.trim();
    // Clearing an already empty box must not discard the filter.
    if (text.isEmpty && _submittedQuery.isEmpty) return;
    setState(() {
      _submittedQuery = text;
      _filter = null;
    });
    if (_submittedQuery.isNotEmpty) {
      ref.read(recentSearchesStorageProvider).whenData((storage) => storage.add('product', _submittedQuery));
    }
  }

  Future<void> _scanAndSearch(String? companyId) async {
    final scanner = ref.read(barcodeScannerServiceProvider);
    final barcode = await scanner.scan(context);
    if (barcode != null) {
      _searchController.text = barcode;
      _submitSearch(barcode, companyId);
    }
  }
}
