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
import '../../../../shared/widgets/panel_columns.dart';
import '../../domain/entities/product.dart';
import '../../domain/product_search_key.dart';
import '../providers/product_list_notifier.dart';
import '../widgets/product_picker_card.dart';

class ProductPickerPage extends ConsumerStatefulWidget {
  const ProductPickerPage({super.key, required this.companyId, required this.onProductSelected});

  final String companyId;
  final void Function(Product) onProductSelected;

  @override
  ConsumerState<ProductPickerPage> createState() => _ProductPickerPageState();
}

class _ProductPickerPageState extends ConsumerState<ProductPickerPage> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  String _submittedQuery = '';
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
    showAppToast(context, title: 'Item added', message: product.productTitle, bottom: 52);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return AppPageScaffold(
      currentPath: '/stock-counts',
      eyebrow: 'Add product',
      title: 'Choose products',
      showBack: true,
      bottomBar: _addedCount > 0
          ? Text(
              '$_addedCount added',
              textAlign: TextAlign.center,
              style: TextStyle(color: t.primary, fontWeight: FontWeight.w700),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: BannerCard(
              tone: AppTone.info,
              icon: Icons.info_outline_rounded,
              title: 'Products from your warehouse',
              message: 'Tap a product to add it to your document. You can adjust quantities on the form.',
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: PanelColumns(
              left: [
                AppSearchField(
                  controller: _searchController,
                  hint: 'Search products',
                  onChanged: _onSearchChanged,
                  onSubmitted: _submitSearch,
                ),
              ],
              right: [_searchKeyDropdown()],
            ),
          ),
          Expanded(child: _buildResults()),
        ],
      ),
    );
  }

  Widget _searchKeyDropdown() {
    return DropdownButtonFormField<int>(
      initialValue: _searchKey,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'Search by'),
      items: ProductSearchKey.labels.entries
          .map((entry) => DropdownMenuItem(value: entry.key, child: Text(entry.value, overflow: TextOverflow.ellipsis)))
          .toList(),
      onChanged: (value) {
        if (value == null) return;
        setState(() => _searchKey = value);
        if (_submittedQuery.isNotEmpty) _submitSearch(_submittedQuery);
      },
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
        message: state.error is ApiException ? (state.error as ApiException).message : 'Unable to load products. Please try again.',
        onRetry: () => ref.read(productListProvider(query).notifier).refresh(),
      );
    }

    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state.items.isEmpty) {
      return const EmptyResultsView(message: 'No products found.');
    }

    return CardListView(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
      gap: 8,
      itemCount: state.items.length,
      itemBuilder: (_, index) {
        final product = state.items[index];
        return ProductPickerCard(product: product, onTap: () => _selectProduct(product));
      },
      footer: state.isLoadingMore
          ? const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()))
          : null,
    );
  }
}
