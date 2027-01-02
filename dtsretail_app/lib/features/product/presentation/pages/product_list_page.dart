import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/storage/display_storage.dart';
import '../../../../core/storage/recent_searches_storage.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../../shared/widgets/app_page_scaffold.dart';
import '../../../../shared/widgets/empty_results_view.dart';
import '../../../../shared/widgets/grouped_list.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../quick_add/presentation/quick_add_doc_button.dart';
import '../../../notifications/presentation/widgets/alerts_action.dart';
import '../../domain/entities/product.dart';
import '../../domain/entities/product_filter.dart';
import '../providers/product_list_notifier.dart';
import '../widgets/product_card.dart';
import '../widgets/product_filter_option_sheet.dart';
import 'product_filter_page.dart';
import '../widgets/product_detail_view.dart';
import '../widgets/product_row.dart';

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
  ProductFilterOption? _type;
  bool? _inStock;
  String _sortBy = 'productCode';
  String _sortDirection = 'asc';
  Timer? _debounce;

  /// The product open beside the results, where there is room. The first one
  /// when null or no longer listed.
  String? _openProduct;

  /// From this width a product opens beside the results.
  static const _splitWidth = 900.0;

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

  bool get _hasSearch => _submittedQuery.isNotEmpty || _type != null || _inStock != null || _filter != null;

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
      productType: _type?.code,
      inStock: _inStock,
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
      if (previous is AuthAuthenticated &&
          (next is! AuthAuthenticated || previous.session.companyId != next.session.companyId)) {
        _debounce?.cancel();
        _searchController.clear();
        setState(() {
          _filter = null;
          _type = null;
          _inStock = null;
          _submittedQuery = '';
        });
      }
    });

    return AppPageScaffold(
      currentPath: '/products',
      title: 'Products',
      trailing: [alertsAction(context, ref)],
      floatingActionButton: const QuickAddDocButton(),
      floatingActionButtonLocation: quickAddTabLocation,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
            child: Row(
              children: [
                Expanded(
                  child: AppSearchField(
                    controller: _searchController,
                    hint: 'Title, code or barcode',
                    onChanged: (value) => _onSearchChanged(value, companyId),
                    onSubmitted: (value) => _submitSearch(value, companyId),
                  ),
                ),
                const SizedBox(width: 8),
                _filterButton(),
              ],
            ),
          ),
          if (companyId != null) _parameters(companyId),
          if (_filter != null && _filter!.active.isNotEmpty) _activeFilters(_filter!),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) =>
                  _buildResultsOrRecent(companyId, split: constraints.maxWidth >= _splitWidth),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openFilters() async {
    final company = _companyId();
    final filter = await showProductFilterPanel(context, initial: _filter ?? const ProductFilter());
    if (filter != null && mounted && company == _companyId()) _applyFilter(filter);
  }

  void _applyFilter(ProductFilter? filter) {
    _changeSearch(() => _filter = filter == null || filter.active.isEmpty ? null : filter);
  }

  void _changeSearch(VoidCallback change) {
    _debounce?.cancel();
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    setState(() {
      _submittedQuery = _searchController.text.trim();
      change();
    });
  }

  Widget _parameters(String companyId) {
    final t = context.tokens;
    Widget field(String name, String value) => Container(
      constraints: const BoxConstraints(minHeight: 42),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: t.border),
      ),
      child: Row(
        children: [
          Text(name, style: TextStyle(fontSize: 12, color: t.muted)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: t.primary, fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),
          Icon(Icons.expand_more_rounded, size: 17, color: t.primary),
        ],
      ),
    );
    final type = InkWell(
      key: const Key('search-type'),
      onTap: () async {
        FocusScope.of(context).unfocus();
        final choice = await showProductFilterOptions(
          context,
          companyId: companyId,
          field: ProductFilterField.productType,
          selected: _type,
        );
        if (mounted && choice != null && _companyId() == companyId) {
          _changeSearch(() => _type = choice.option);
        }
      },
      child: field('Type', _type?.label ?? 'All'),
    );
    const labels = ['All', 'In Stock', 'No Stock'];
    final index = _inStock == null
        ? 0
        : _inStock!
        ? 1
        : 2;
    final stock = PopupMenuButton<int>(
      key: const Key('search-stock'),
      tooltip: 'Stock availability',
      initialValue: index,
      onSelected: (i) => _changeSearch(() => _inStock = i == 0 ? null : i == 1),
      itemBuilder: (_) => [
        for (var i = 0; i < labels.length; i++)
          CheckedPopupMenuItem(value: i, checked: i == index, child: Text(labels[i])),
      ],
      child: field('Stock', labels[index]),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: LayoutBuilder(
        builder: (context, size) {
          if (size.maxWidth < 290 || MediaQuery.textScalerOf(context).scale(13) > 16) {
            return Column(children: [type, const SizedBox(height: 6), stock]);
          }
          return Row(
            children: [
              Expanded(child: type),
              const SizedBox(width: 8),
              Expanded(child: stock),
            ],
          );
        },
      ),
    );
  }

  Widget _filterButton() {
    final t = context.tokens;
    final count = _filter?.active.length ?? 0;
    return Badge(
      isLabelVisible: count > 0,
      label: Text('$count'),
      backgroundColor: t.fill,
      child: SizedBox(
        width: 48,
        height: 48,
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 12, 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              state.isLoading || state.error != null ? 'Results' : '$total ${_filter == null ? 'found' : 'filtered'}',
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
          const SizedBox(width: 10),
          const _ViewSwitch(),
        ],
      ),
    );
  }

  Widget _activeFilters(ProductFilter filter) {
    final t = context.tokens;
    return SizedBox(
      height: 48,
      child: ListView(
        key: const Key('active-filters'),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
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
                onDeleted: () => _applyFilter(entry.without),
              ),
            ),
          if (filter.active.length > 1) TextButton(onPressed: () => _applyFilter(null), child: const Text('Clear all')),
        ],
      ),
    );
  }

  Widget _buildResultsOrRecent(String? companyId, {required bool split}) {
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
            return GroupedListView(
              padding: const EdgeInsets.fromLTRB(12, 14, 12, 20),
              header: const Padding(
                padding: EdgeInsets.only(left: 2, bottom: 8),
                child: SectionHeading('Recent searches'),
              ),
              itemCount: terms.length,
              itemBuilder: (_, index, place) => LinkRow(
                label: terms[index],
                place: place,
                icon: Icons.history_rounded,
                onTap: () {
                  _searchController.text = terms[index];
                  _submitSearch(terms[index], companyId);
                },
              ),
            );
          },
        ),
        loading: () => const SizedBox.shrink(),
        error: (_, __) => const SizedBox.shrink(),
      );
    }

    final query = _query(companyId);
    final items = ref.watch(productListProvider(query).select((state) => state.items));
    final results = Column(
      children: [
        _resultsHeader(companyId),
        Expanded(child: _results(query, split: split)),
      ],
    );
    if (!split || items.isEmpty) return results;
    final open = _openIn(items);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(flex: 8, child: results),
        Expanded(
          flex: 5,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 10, 12, 12),
            child: AppCard(
              padding: EdgeInsets.zero,
              child: ProductDetailView(
                productKey: (
                  companyId: open.companyId,
                  productTypeCode: open.productTypeCode,
                  productCode: open.productCode,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Product _openIn(List<Product> items) =>
      items.firstWhere((product) => product.heroTag == _openProduct, orElse: () => items.first);

  Widget _results(ProductListQuery query, {required bool split}) {
    final state = ref.watch(productListProvider(query));
    final view = ref.watch(productViewProvider);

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
      return switch (view) {
        ProductView.list => GroupedListView(
          itemCount: 8,
          itemBuilder: (_, _, place) => ProductRowSkeleton(place: place),
        ),
        ProductView.cards => _grid(8, (_, _) => const ProductCardSkeleton()),
      };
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

    final open = split ? _openIn(state.items) : null;
    void show(Product product) {
      if (split) {
        setState(() => _openProduct = product.heroTag);
      } else {
        context.push('/products/${product.companyId}/${product.productTypeCode}/${product.productCode}');
      }
    }

    // The open product shows the same cover beside the results.
    String? tag(Product product) => split ? '${product.heroTag}-result' : null;
    final footer = state.isLoadingMore
        ? const Center(
            child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()),
          )
        : null;
    return RefreshIndicator(
      onRefresh: () => ref.read(productListProvider(query).notifier).refresh(),
      child: switch (view) {
        ProductView.list => GroupedListView(
          controller: _scrollController,
          wideFrom: 540,
          padding: EdgeInsets.fromLTRB(12, 4, 12, 20),
          heading: ProductRow.headingWithStock,
          itemCount: state.items.length,
          itemBuilder: (_, index, place) {
            final product = state.items[index];
            return ProductRow(
              product: product,
              place: place,
              selected: identical(product, open),
              heroTag: tag(product),
              onTap: () => show(product),
              stockButton: true,
            );
          },
          footer: footer,
        ),
        ProductView.cards => _grid(
          state.items.length,
          (_, index) {
            final product = state.items[index];
            return ProductCard(
              product: product,
              selected: identical(product, open),
              heroTag: tag(product),
              onTap: () => show(product),
            );
          },
          controller: _scrollController,
          footer: footer,
        ),
      },
    );
  }

  Widget _grid(int count, IndexedWidgetBuilder builder, {ScrollController? controller, Widget? footer}) =>
      CustomScrollView(
        controller: controller,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(12, 4, 12, 20),
            sliver: SliverLayoutBuilder(
              builder: (context, constraints) {
                // Same columns as the grid works out, so each card knows its width.
                const maxWidth = 190.0, gap = 8.0;
                final room = constraints.crossAxisExtent;
                final columns = (room / (maxWidth + gap)).ceil().clamp(1, 99);
                final width = (room - gap * (columns - 1)) / columns;
                return SliverGrid.builder(
                  gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: maxWidth,
                    mainAxisExtent: ProductCard.heightFor(context, width: width),
                    mainAxisSpacing: gap,
                    crossAxisSpacing: gap,
                  ),
                  itemCount: count,
                  itemBuilder: builder,
                );
              },
            ),
          ),
          SliverToBoxAdapter(child: footer),
        ],
      );

  void _onSearchChanged(String value, String? companyId) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () => _submitSearch(value, companyId));
  }

  void _submitSearch(String value, String? companyId) {
    _debounce?.cancel();
    if (companyId == null) return;
    final text = value.trim();
    // Keyword edits leave all other criteria in place.
    if (text.isEmpty && _submittedQuery.isEmpty) return;
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    setState(() {
      _submittedQuery = text;
    });
    if (_submittedQuery.isNotEmpty) {
      ref.read(recentSearchesStorageProvider).whenData((storage) => storage.add('product', _submittedQuery));
    }
  }
}

/// Switches the results between compact rows and large covers.
class _ViewSwitch extends ConsumerWidget {
  const _ViewSwitch();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final selected = ref.watch(productViewProvider);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: t.skeleton, borderRadius: BorderRadius.circular(AppRadii.control)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (view, icon, label) in const [
            (ProductView.list, Icons.format_list_bulleted_rounded, 'Show as list'),
            (ProductView.cards, Icons.grid_view_rounded, 'Show as cards'),
          ])
            Semantics(
              selected: view == selected,
              child: IconButton(
                tooltip: label,
                constraints: const BoxConstraints.tightFor(width: 46, height: 42),
                padding: EdgeInsets.zero,
                style: IconButton.styleFrom(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  backgroundColor: view == selected ? t.surface : Colors.transparent,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.control - 3)),
                ),
                icon: Icon(icon, size: 20, color: view == selected ? t.primary : t.muted),
                onPressed: () => ref.read(productViewProvider.notifier).state = view,
              ),
            ),
        ],
      ),
    );
  }
}
