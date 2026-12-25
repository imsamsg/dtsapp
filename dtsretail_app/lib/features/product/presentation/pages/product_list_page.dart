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
import '../../../authentication/presentation/providers/auth_providers.dart';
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
  int _searchKey = 0;
  String _sortBy = 'productCode';
  String _sortDirection = 'asc';
  Timer? _debounce;

  static const _searchKeyLabels = {
    0: 'Any',
    1: 'Code',
    3: 'Barcode',
    4: 'Title',
  };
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

  void _onScroll() {
    if (_submittedQuery.isEmpty) return;
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 300) {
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
      searchKey: _searchKey,
      sortBy: _sortBy,
      sortDirection: _sortDirection,
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    final companyId = authState is AuthAuthenticated
        ? authState.session.companyId
        : null;

    return AppPageScaffold(
      currentPath: '/products',
      eyebrow: 'Catalogue',
      title: 'Products',
      trailing: [
        AppHeaderAction(
          icon: Icons.qr_code_scanner_rounded,
          label: 'Scan',
          onPressed: () => _scanAndSearch(companyId),
        ),
      ],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: AppSearchField(
              controller: _searchController,
              hint: 'Search products or SKU',
              onChanged: (value) => _onSearchChanged(value, companyId),
              onSubmitted: (value) => _submitSearch(value, companyId),
              onScan: () => _scanAndSearch(companyId),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: SectionHeading(
              _submittedQuery.isEmpty ? 'Recent searches' : 'Results',
              trailing: 'Filters',
              onTrailingTap: _openFilters,
            ),
          ),
          Expanded(child: _buildResultsOrRecent(companyId)),
        ],
      ),
    );
  }

  Future<void> _openFilters() {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          final currentSort = _sortOptions.indexWhere(
            (o) => o.sortBy == _sortBy && o.sortDirection == _sortDirection,
          );
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Filter products',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<int>(
                    initialValue: _searchKey,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Search by'),
                    items: [
                      for (final entry in _searchKeyLabels.entries)
                        DropdownMenuItem(
                          value: entry.key,
                          child: Text(entry.value),
                        ),
                    ],
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() => _searchKey = value);
                      setSheetState(() {});
                    },
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<int>(
                    initialValue: currentSort,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Sort by'),
                    items: [
                      for (var i = 0; i < _sortOptions.length; i++)
                        DropdownMenuItem(
                          value: i,
                          child: Text(_sortOptions[i].label),
                        ),
                    ],
                    onChanged: (value) {
                      if (value == null) return;
                      final option = _sortOptions[value];
                      setState(() {
                        _sortBy = option.sortBy;
                        _sortDirection = option.sortDirection;
                      });
                      setSheetState(() {});
                    },
                  ),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    child: const Text('Done'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildResultsOrRecent(String? companyId) {
    if (companyId == null) return const SizedBox.shrink();

    if (_submittedQuery.isEmpty) {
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
                message: 'Search by SKU, product title or scan a barcode.',
              );
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              children: [
                AppCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  child: Column(
                    children: [
                      for (final term in terms)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            Icons.history_rounded,
                            color: context.tokens.muted,
                          ),
                          title: Text(
                            term,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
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
      return const Center(child: CircularProgressIndicator());
    }

    if (state.items.isEmpty) {
      return const EmptyResultsView(message: 'No products found.');
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(productListProvider(query).notifier).refresh(),
      child: ListView.separated(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        itemCount: state.items.length + (state.isLoadingMore ? 1 : 0),
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          if (index >= state.items.length) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: CircularProgressIndicator(),
              ),
            );
          }
          final product = state.items[index];
          return ProductCard(
            product: product,
            onTap: () => context.push(
              '/products/${product.companyId}/${product.productTypeCode}/${product.productCode}',
            ),
          );
        },
      ),
    );
  }

  void _onSearchChanged(String value, String? companyId) {
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 400),
      () => _submitSearch(value, companyId),
    );
  }

  void _submitSearch(String value, String? companyId) {
    _debounce?.cancel();
    if (companyId == null) return;
    setState(() => _submittedQuery = value.trim());
    if (_submittedQuery.isNotEmpty) {
      ref
          .read(recentSearchesStorageProvider)
          .whenData((storage) => storage.add('product', _submittedQuery));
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
