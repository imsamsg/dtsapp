import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../shared/widgets/empty_results_view.dart';
import '../../domain/entities/product.dart';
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
  int _searchKey = 0;
  int _addedCount = 0;
  Timer? _debounce;

  static const _searchKeyLabels = {0: 'Any', 1: 'Code', 3: 'Barcode', 4: 'Title'};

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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Added: ${product.productTitle}'), duration: const Duration(seconds: 1)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Add Product'),
        actions: [
          if (_addedCount > 0)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(child: Text('$_addedCount added', style: const TextStyle(fontWeight: FontWeight.w600))),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                labelText: 'Search products',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onChanged: _onSearchChanged,
              onSubmitted: _submitSearch,
            ),
          ),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: _searchKeyDropdown()),
          const SizedBox(height: 4),
          Expanded(child: _buildResults()),
        ],
      ),
    );
  }

  Widget _searchKeyDropdown() {
    return DropdownButtonFormField<int>(
      initialValue: _searchKey,
      isExpanded: true,
      decoration: InputDecoration(
        isDense: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      ),
      items: _searchKeyLabels.entries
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
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('Search by code, barcode, or title to find a product.', textAlign: TextAlign.center),
        ),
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

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(vertical: 4),
      itemCount: state.items.length + (state.isLoadingMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index >= state.items.length) {
          return const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()));
        }
        final product = state.items[index];
        return ProductPickerCard(product: product, onTap: () => _selectProduct(product));
      },
    );
  }
}
