import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../../shared/widgets/app_page_scaffold.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../../../shared/widgets/empty_results_view.dart';
import '../../../../shared/widgets/grouped_list.dart';
import '../../domain/entities/product.dart';
import '../../domain/product_search_key.dart';
import '../providers/product_list_notifier.dart';
import '../widgets/product_row.dart';

class ProductPickerPage extends ConsumerStatefulWidget {
  const ProductPickerPage({
    super.key,
    required this.companyId,
    required this.onProductSelected,
    this.initialSearch = '',
  });

  final String companyId;
  final void Function(Product) onProductSelected;

  /// Searched for when the page opens.
  final String initialSearch;

  @override
  ConsumerState<ProductPickerPage> createState() => _ProductPickerPageState();
}

class _ProductPickerPageState extends ConsumerState<ProductPickerPage> {
  late final _searchController = TextEditingController(text: widget.initialSearch);
  final _scrollController = ScrollController();
  late String _submittedQuery = widget.initialSearch;
  int _searchKey = ProductSearchKey.any;
  int _addedCount = 0;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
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
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 300) {
      ref.read(productListProvider(_query()).notifier).loadMore();
    }
  }

  ProductListQuery _query() {
    return ProductListQuery(companyId: widget.companyId, searchString: _submittedQuery, searchKey: _searchKey);
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () => _submitSearch(value));
  }

  void _submitSearch(String value) {
    _debounce?.cancel();
    setState(() => _submittedQuery = value.trim());
  }

  void _selectProduct(Product product) {
    widget.onProductSelected(product);
    setState(() => _addedCount++);
    showAppToast(context, title: 'Item added', message: product.productTitle, bottom: 76);
  }

  @override
  Widget build(BuildContext context) {
    return AppPageScaffold(
      currentPath: '/products',
      title: 'Add products',
      subtitle: 'Tap a product to add one of it',
      showBack: true,
      showBottomNav: false,
      bottomBar: BottomActions(
        children: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(_addedCount == 0 ? 'Done' : 'Done · $_addedCount added'),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Row(
              children: [
                Expanded(
                  child: AppSearchField(
                    controller: _searchController,
                    hint: 'Title, code or barcode',
                    onChanged: _onSearchChanged,
                    onSubmitted: _submitSearch,
                  ),
                ),
                const SizedBox(width: 8),
                _searchKeyMenu(),
              ],
            ),
          ),
          Expanded(child: _buildResults()),
        ],
      ),
    );
  }

  Widget _searchKeyMenu() {
    final t = context.tokens;
    return PopupMenuButton<int>(
      tooltip: 'Search by',
      initialValue: _searchKey,
      onSelected: (value) => setState(() => _searchKey = value),
      itemBuilder: (_) => [
        for (final entry in ProductSearchKey.labels.entries) PopupMenuItem(value: entry.key, child: Text(entry.value)),
      ],
      child: Container(
        height: 48,
        constraints: const BoxConstraints(maxWidth: 140),
        padding: const EdgeInsets.only(left: 12, right: 8),
        decoration: BoxDecoration(color: t.tint, borderRadius: BorderRadius.circular(AppRadii.control)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                ProductSearchKey.labels[_searchKey]!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: t.primary, fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
            Icon(Icons.expand_more_rounded, size: 20, color: t.primary),
          ],
        ),
      ),
    );
  }

  Widget _buildResults() {
    if (_submittedQuery.isEmpty) {
      return const EmptyResultsView(
        icon: Icons.search_rounded,
        message: 'Search by code, barcode, or title to find a product.',
      );
    }

    final query = _query();
    final state = ref.watch(productListProvider(query));

    if (state.error != null) {
      return AppErrorView(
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

    return GroupedListView(
      controller: _scrollController,
      heading: ProductRow.heading,
      itemCount: state.items.length,
      itemBuilder: (_, index, place) {
        final product = state.items[index];
        return ProductRow(
          product: product,
          place: place,
          heroTag: '${product.heroTag}-picker',
          onTap: () => _selectProduct(product),
        );
      },
      footer: state.isLoadingMore
          ? const Center(
              child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()),
            )
          : null,
    );
  }
}
