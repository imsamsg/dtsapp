# Product Picker for Stock Count (Part 1) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace Stock Count's scan-only item entry with a scan-or-search choice — a new, reusable `ProductPickerPage` (full-screen search, lean result cards, stays open across multiple adds) wired in alongside the existing scan button.

**Architecture:** `ProductPickerPage` lives in the `product` feature module and reuses the existing `productListProvider`/`ProductListQuery` search infrastructure verbatim — no new search state machinery. It takes `onProductSelected` as an ordinary constructor parameter and is pushed via plain `Navigator.push`, not a GoRouter route, mirroring `WarehousePickerSheet`'s existing precedent for in-workflow pickers. `StockCountFormPage`'s scan-handler merge logic is extracted into a shared method (`_addOrMergeProduct`) driving both the scan and picker entry points identically.

**Tech Stack:** Flutter 3.44.6 / Dart ^3.8.1, Riverpod (`flutter_riverpod`) — no new packages.

## Global Constraints

- `ProductPickerPage` takes `companyId` and `onProductSelected: void Function(Product)` as constructor parameters — never reads `authStateProvider` itself, matching `WarehousePickerSheet`'s existing pattern (caller already has the session in scope).
- Pushed via `Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProductPickerPage(...)))`, **not** registered in `router.dart`, and **never** via `context.push(..., extra: callback)` — a closure must never be passed through GoRouter's `extra`.
- The picker never pops on selection. Tapping a result calls `onProductSelected(product)` immediately and the page stays open; the user taps the app bar's back button when done.
- No recent-search chips, no configuration object, no discontinued-product filtering — see the spec's Explicitly-out-of-scope list.
- Reuse `productListProvider`/`ProductListQuery` directly for search + infinite scroll — do not create a second list-state notifier for the same job.
- All `flutter`/`dart` commands below assume the working directory is `dtsretail_app/` (the Flutter project root).

---

## Task 1: `EmptyResultsView` shared widget

**Files:**
- Create: `dtsretail_app/lib/shared/widgets/empty_results_view.dart`
- Modify: `dtsretail_app/lib/features/product/presentation/pages/product_list_page.dart`
- Test: `dtsretail_app/test/shared/widgets/empty_results_view_test.dart` (new)

**Interfaces:**
- Produces: `EmptyResultsView({IconData icon = Icons.inventory_2_outlined, required String message})`. Consumed by Task 3 (`ProductPickerPage`) and this task's own update to `ProductListPage`.

Both `ProductListPage` and the new `ProductPickerPage` need an identical "no results" empty state. `ProductListPage` already has one as a private `_EmptyResults` class — promoting it to a shared widget (the same "second real consumer justifies extraction" reasoning already applied to `InfoSectionCard` in an earlier plan) avoids duplicating it.

- [ ] **Step 1: Write the failing test**

Create `dtsretail_app/test/shared/widgets/empty_results_view_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/shared/widgets/empty_results_view.dart';

void main() {
  testWidgets('renders the given message', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: EmptyResultsView(message: 'No products found.'))),
    );

    expect(find.text('No products found.'), findsOneWidget);
    expect(find.byIcon(Icons.inventory_2_outlined), findsOneWidget);
  });

  testWidgets('renders a custom icon when given one', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: EmptyResultsView(icon: Icons.search_off, message: 'Nothing here.')),
      ),
    );

    expect(find.byIcon(Icons.search_off), findsOneWidget);
    expect(find.text('Nothing here.'), findsOneWidget);
  });
}
```

- [ ] **Step 2: Run it to verify it fails**

```bash
flutter test test/shared/widgets/empty_results_view_test.dart
```

Expected: FAIL to compile — the widget doesn't exist yet.

- [ ] **Step 3: Implement `EmptyResultsView`**

Create `dtsretail_app/lib/shared/widgets/empty_results_view.dart`:

```dart
import 'package:flutter/material.dart';
import '../../app/theme/app_theme.dart';

class EmptyResultsView extends StatelessWidget {
  const EmptyResultsView({super.key, this.icon = Icons.inventory_2_outlined, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: AppColors.neutral.withValues(alpha: 0.6)),
          const SizedBox(height: 12),
          Text(message),
        ],
      ),
    );
  }
}
```

- [ ] **Step 4: Run it to verify it passes**

```bash
flutter test test/shared/widgets/empty_results_view_test.dart
```

Expected: `00:0X +2: All tests passed!`

- [ ] **Step 5: Switch `ProductListPage` to the shared widget**

In `dtsretail_app/lib/features/product/presentation/pages/product_list_page.dart`, add the import:

```dart
import '../../../../shared/widgets/empty_results_view.dart';
```

Replace the `_EmptyResults()` call site (inside `_buildResultsOrRecent`):

```dart
    if (state.items.isEmpty) {
      return const EmptyResultsView(message: 'No products found.');
    }
```

Then delete the entire private `_EmptyResults` class (the `class _EmptyResults extends StatelessWidget { ... }` block) from the bottom of the file — it's now dead code, replaced by the shared widget.

- [ ] **Step 6: Run the product list test to confirm it's unaffected**

```bash
flutter test test/features/product/presentation/product_list_page_test.dart
```

Expected: all tests pass — same rendered output (`'No products found.'` text, same icon), different source file, so any existing empty-state test continues to pass unmodified.

- [ ] **Step 7: Run the full suite**

```bash
flutter test
flutter analyze
```

Expected: all tests pass, `flutter analyze` clean.

- [ ] **Step 8: Commit**

```bash
git add lib/shared/widgets/empty_results_view.dart lib/features/product/presentation/pages/product_list_page.dart test/shared/widgets/empty_results_view_test.dart
git commit -m "Promote ProductListPage's empty state to shared EmptyResultsView"
```

---

## Task 2: `ProductPickerCard`

**Files:**
- Create: `dtsretail_app/lib/features/product/presentation/widgets/product_picker_card.dart`
- Test: `dtsretail_app/test/features/product/presentation/widgets/product_picker_card_test.dart` (new)

**Interfaces:**
- Consumes: `Product` entity (existing), `ProductImage` widget (existing).
- Produces: `ProductPickerCard({required Product product, required VoidCallback onTap})`. Consumed by Task 3.

- [ ] **Step 1: Write the failing test**

Create `dtsretail_app/test/features/product/presentation/widgets/product_picker_card_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/features/product/domain/entities/product.dart';
import 'package:dtsretail_app/features/product/presentation/widgets/product_picker_card.dart';

const _product = Product(
  companyId: 'BAS',
  productTypeCode: 'BOOK',
  productCode: 'P001',
  productBarcode: '9991234567',
  productTitle: 'Sample Product',
  productBrand: 'Acme',
  isEnabled: true,
  isDiscontinued: false,
  priceWithGst: 12.5,
  priceWithoutGst: 11.5,
  cost: 6,
  uom: 'EA',
  qtyOnHand: 42,
);

void main() {
  testWidgets('shows title, code, barcode, and qty on hand', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: ProductPickerCard(product: _product, onTap: () {}))),
    );

    expect(find.text('Sample Product'), findsOneWidget);
    expect(find.text('P001'), findsOneWidget);
    expect(find.text('9991234567'), findsOneWidget);
    expect(find.textContaining('42'), findsOneWidget);
  });

  testWidgets('calls onTap when tapped', (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: ProductPickerCard(product: _product, onTap: () => tapped = true))),
    );

    await tester.tap(find.byType(ProductPickerCard));
    expect(tapped, isTrue);
  });

  testWidgets('omits the barcode row when the product has no barcode', (tester) async {
    const noBarcode = Product(
      companyId: 'BAS',
      productTypeCode: 'BOOK',
      productCode: 'P002',
      productBarcode: '',
      productTitle: 'No Barcode Product',
      productBrand: '',
      isEnabled: true,
      isDiscontinued: false,
      priceWithGst: 5,
      priceWithoutGst: 4.5,
      cost: 2,
      uom: 'EA',
      qtyOnHand: 0,
    );

    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: ProductPickerCard(product: noBarcode, onTap: () {}))),
    );

    expect(find.text('No Barcode Product'), findsOneWidget);
    expect(find.text('P002'), findsOneWidget);
  });
}
```

- [ ] **Step 2: Run it to verify it fails**

```bash
flutter test test/features/product/presentation/widgets/product_picker_card_test.dart
```

Expected: FAIL to compile — `ProductPickerCard` doesn't exist yet.

- [ ] **Step 3: Implement `ProductPickerCard`**

Create `dtsretail_app/lib/features/product/presentation/widgets/product_picker_card.dart`:

```dart
import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../domain/entities/product.dart';
import 'product_image.dart';

class ProductPickerCard extends StatelessWidget {
  const ProductPickerCard({super.key, required this.product, required this.onTap});

  final Product product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 8, offset: const Offset(0, 2))],
        ),
        child: Row(
          children: [
            SizedBox(
              width: 56,
              height: 56,
              child: ProductImage(
                imageUrl: product.imageUrl,
                heroTag: '${product.heroTag}-picker',
                borderRadius: 10,
                fallbackIconSize: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.productTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  const SizedBox(height: 2),
                  Text(product.productCode, style: const TextStyle(fontSize: 12, color: AppColors.neutral)),
                  if (product.productBarcode.isNotEmpty)
                    Text(product.productBarcode, style: const TextStyle(fontSize: 11, color: AppColors.neutral)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text('Qty: ${product.qtyOnHand.toStringAsFixed(0)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}
```

The `-picker` suffix on the `heroTag` keeps it distinct from the identical product's `Hero` tag already used by `ProductCard`/`ProductDetailPage`, avoiding any tag collision if a future screen ever hosts both simultaneously.

- [ ] **Step 4: Run it to verify it passes, then the full suite**

```bash
flutter test test/features/product/presentation/widgets/product_picker_card_test.dart
flutter test
```

Expected: `00:0X +3: All tests passed!` then a fully green full suite.

- [ ] **Step 5: Commit**

```bash
git add lib/features/product/presentation/widgets/product_picker_card.dart test/features/product/presentation/widgets/product_picker_card_test.dart
git commit -m "Add ProductPickerCard"
```

---

## Task 3: `ProductPickerPage`

**Files:**
- Create: `dtsretail_app/lib/features/product/presentation/pages/product_picker_page.dart`
- Test: `dtsretail_app/test/features/product/presentation/pages/product_picker_page_test.dart` (new)

**Interfaces:**
- Consumes: `productListProvider`/`ProductListQuery` (existing, from `product_list_notifier.dart`), `ProductPickerCard` (Task 2), `EmptyResultsView` (Task 1).
- Produces: `ProductPickerPage({required String companyId, required void Function(Product) onProductSelected})`. Consumed by Task 4.

- [ ] **Step 1: Write the failing test**

Create `dtsretail_app/test/features/product/presentation/pages/product_picker_page_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/features/product/domain/entities/product.dart';
import 'package:dtsretail_app/features/product/domain/repository/product_repository.dart';
import 'package:dtsretail_app/features/product/presentation/pages/product_picker_page.dart';
import 'package:dtsretail_app/features/product/presentation/providers/product_providers.dart';

Product _product(String code, {String title = 'Product'}) {
  return Product(
    companyId: 'BAS',
    productTypeCode: 'BOOK',
    productCode: code,
    productBarcode: '999$code',
    productTitle: '$title $code',
    productBrand: 'Acme',
    isEnabled: true,
    isDiscontinued: false,
    priceWithGst: 10,
    priceWithoutGst: 9,
    cost: 5,
    uom: 'EA',
    qtyOnHand: 3,
  );
}

class _FakeProductRepository implements ProductRepository {
  _FakeProductRepository(this._pages);
  final List<List<Product>> _pages;
  String? lastSearchString;
  int? lastSearchKey;

  @override
  Future<ProductSearchResult> search({
    required String companyId,
    String? searchString,
    int searchKey = 0,
    int page = 0,
    int size = 20,
    String sortBy = 'productCode',
    String sortDirection = 'asc',
  }) async {
    lastSearchString = searchString;
    lastSearchKey = searchKey;
    final items = page < _pages.length ? _pages[page] : const <Product>[];
    return ProductSearchResult(items: items, totalElements: _pages.expand((p) => p).length, totalPages: _pages.length);
  }

  @override
  Future<Product> getDetail({required String companyId, required String productTypeCode, required String productCode}) {
    throw UnimplementedError();
  }
}

Widget _buildHarness(ProductRepository repo, void Function(Product) onSelected) {
  return ProviderScope(
    overrides: [productRepositoryProvider.overrideWithValue(repo)],
    child: MaterialApp(
      home: ProductPickerPage(companyId: 'BAS', onProductSelected: onSelected),
    ),
  );
}

void main() {
  testWidgets('shows a placeholder before any search is submitted', (tester) async {
    await tester.pumpWidget(_buildHarness(_FakeProductRepository([[]]), (_) {}));
    await tester.pumpAndSettle();

    expect(find.textContaining('Search by code, barcode, or title'), findsOneWidget);
  });

  testWidgets('typing submits a search after the debounce and shows results', (tester) async {
    final repo = _FakeProductRepository([
      [_product('P001', title: 'Widget')],
    ]);
    await tester.pumpWidget(_buildHarness(repo, (_) {}));

    await tester.enterText(find.byType(TextField), 'widget');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(find.textContaining('Widget P001'), findsOneWidget);
    expect(repo.lastSearchString, 'widget');
  });

  testWidgets('changing the search key re-queries with the new key', (tester) async {
    final repo = _FakeProductRepository([
      [_product('P001')],
    ]);
    await tester.pumpWidget(_buildHarness(repo, (_) {}));

    await tester.enterText(find.byType(TextField), 'abc');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(repo.lastSearchKey, 0);

    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Barcode').last);
    await tester.pumpAndSettle();

    expect(repo.lastSearchKey, 3);
  });

  testWidgets('tapping a card calls onProductSelected and the page stays open', (tester) async {
    final repo = _FakeProductRepository([
      [_product('P001', title: 'Widget')],
    ]);
    final selected = <Product>[];
    await tester.pumpWidget(_buildHarness(repo, selected.add));

    await tester.enterText(find.byType(TextField), 'widget');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(ProductPickerCard));
    await tester.pump();

    expect(selected, hasLength(1));
    expect(selected.single.productCode, 'P001');
    // Still on the picker — the results are still visible, nothing popped.
    expect(find.textContaining('Widget P001'), findsOneWidget);
  });

  testWidgets('the app bar counter increments with each selection', (tester) async {
    final repo = _FakeProductRepository([
      [_product('P001', title: 'Widget')],
    ]);
    await tester.pumpWidget(_buildHarness(repo, (_) {}));

    await tester.enterText(find.byType(TextField), 'widget');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(find.textContaining('added'), findsNothing);

    await tester.tap(find.byType(ProductPickerCard));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2)); // let the SnackBar auto-dismiss

    expect(find.text('1 added'), findsOneWidget);
  });

  testWidgets('shows an empty state when no products match', (tester) async {
    final repo = _FakeProductRepository([[]]);
    await tester.pumpWidget(_buildHarness(repo, (_) {}));

    await tester.enterText(find.byType(TextField), 'nothing');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(find.text('No products found.'), findsOneWidget);
  });
}
```

- [ ] **Step 2: Run it to verify it fails**

```bash
flutter test test/features/product/presentation/pages/product_picker_page_test.dart
```

Expected: FAIL to compile — `product_picker_page.dart` doesn't exist yet.

- [ ] **Step 3: Implement `ProductPickerPage`**

Create `dtsretail_app/lib/features/product/presentation/pages/product_picker_page.dart`:

```dart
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
```

- [ ] **Step 4: Run it to verify it passes, then the full suite**

```bash
flutter test test/features/product/presentation/pages/product_picker_page_test.dart
flutter test
flutter analyze
```

Expected: `00:0X +6: All tests passed!` then a fully green full suite, `flutter analyze` clean.

- [ ] **Step 5: Commit**

```bash
git add lib/features/product/presentation/pages/product_picker_page.dart test/features/product/presentation/pages/product_picker_page_test.dart
git commit -m "Add ProductPickerPage, reusing the existing product search/pagination infrastructure"
```

---

## Task 4: Stock Count form integration

**Files:**
- Modify: `dtsretail_app/lib/features/stock_count/presentation/widgets/barcode_scan_line_entry.dart`
- Modify: `dtsretail_app/lib/features/stock_count/presentation/pages/stock_count_form_page.dart`
- Modify: `dtsretail_app/test/features/stock_count/presentation/stock_count_form_page_test.dart`

**Interfaces:**
- Consumes: `ProductPickerPage` (Task 3).
- Produces: `BarcodeScanLineEntry` gains an `onSearchPressed` parameter (rendered as a second button alongside the existing scan button). `_StockCountFormPageState` gains `_addOrMergeProduct(Product)`, shared by both the scan handler and the new picker callback.

- [ ] **Step 1: Update `BarcodeScanLineEntry` to render two buttons**

Replace the full contents of `dtsretail_app/lib/features/stock_count/presentation/widgets/barcode_scan_line_entry.dart`:

```dart
import 'package:flutter/material.dart';
import '../../domain/entities/stock_count_line.dart';

class BarcodeScanLineEntry extends StatelessWidget {
  const BarcodeScanLineEntry({
    super.key,
    required this.lines,
    required this.onScanPressed,
    required this.onSearchPressed,
    required this.onQtyChanged,
    required this.onRemove,
  });

  final List<StockCountLine> lines;
  final VoidCallback onScanPressed;
  final VoidCallback onSearchPressed;
  final void Function(int index, double qty) onQtyChanged;
  final void Function(int index) onRemove;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onScanPressed,
                  icon: const Icon(Icons.qr_code_scanner),
                  label: const Text('Scan barcode'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onSearchPressed,
                  icon: const Icon(Icons.search),
                  label: const Text('Search product'),
                ),
              ),
            ],
          ),
        ),
        ...lines.asMap().entries.map((entry) {
          final index = entry.key;
          final line = entry.value;
          return ListTile(
            key: ValueKey('${line.productTypeCode}_${line.productCode}'),
            title: Text(line.productTitle.isEmpty ? line.productCode : line.productTitle),
            subtitle: Text(line.productCode),
            trailing: SizedBox(
              width: 140,
              child: Row(
                children: [
                  Expanded(
                    child: _QtyField(
                      qty: line.countQty,
                      onChanged: (qty) => onQtyChanged(index, qty),
                    ),
                  ),
                  IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => onRemove(index)),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

/// Qty input for a single line. Because the containing `ListTile` is keyed
/// by product identity (not list index — see the `ValueKey` above), the same
/// row/field is reused when its `qty` changes programmatically (e.g. a
/// rescan merging into the existing line bumps `countQty`) rather than by
/// the user typing into it. `TextFormField`'s `initialValue` is only applied
/// once, in `initState` — a later change to `initialValue` on an already-
/// built field is silently ignored — so a plain `TextFormField` would keep
/// showing the pre-merge quantity until the user happened to touch the
/// field. This widget owns its `TextEditingController` and explicitly
/// re-syncs it in `didUpdateWidget` whenever `qty` changes externally, but
/// only while the field is unfocused, so it never clobbers text the user is
/// actively editing (during typing, `qty` and the controller's text are
/// already in agreement, so no sync is needed).
class _QtyField extends StatefulWidget {
  const _QtyField({required this.qty, required this.onChanged});

  final double qty;
  final ValueChanged<double> onChanged;

  @override
  State<_QtyField> createState() => _QtyFieldState();
}

class _QtyFieldState extends State<_QtyField> {
  late final TextEditingController _controller;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.qty.toString());
  }

  @override
  void didUpdateWidget(covariant _QtyField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.qty != oldWidget.qty && !_focusNode.hasFocus) {
      // Deferred to a post-frame callback: assigning to the controller's
      // text synchronously here would notify the TextFormField's internal
      // listener, which calls setState while this widget's ancestors (the
      // page's Form) are still mid-build, and Flutter forbids that
      // ("setState() or markNeedsBuild() called during build").
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_focusNode.hasFocus) {
          _controller.text = widget.qty.toString();
        }
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: _controller,
      focusNode: _focusNode,
      keyboardType: TextInputType.number,
      decoration: const InputDecoration(labelText: 'Qty'),
      onChanged: (value) => widget.onChanged(double.tryParse(value) ?? widget.qty),
    );
  }
}
```

(Only the button section changed — the line-list rendering and `_QtyField` are untouched, reproduced here in full per plan convention.)

- [ ] **Step 2: Update `StockCountFormPage` to extract the merge logic and wire the picker**

In `dtsretail_app/lib/features/stock_count/presentation/pages/stock_count_form_page.dart`, add the import:

```dart
import '../../../product/domain/entities/product.dart';
import '../../../product/presentation/pages/product_picker_page.dart';
```

Replace the `BarcodeScanLineEntry(...)` call site inside `build()`:

```dart
            BarcodeScanLineEntry(
              lines: _lines,
              onScanPressed: () => _scanAndAddLine(session.companyId),
              onSearchPressed: () => _openProductPicker(session.companyId),
              onQtyChanged: (index, qty) => setState(() {
                final line = _lines[index];
                _lines[index] = StockCountLine(
                  productCode: line.productCode,
                  productTypeCode: line.productTypeCode,
                  productTitle: line.productTitle,
                  priceWithGst: line.priceWithGst,
                  cost: line.cost,
                  countQty: qty,
                );
              }),
              onRemove: (index) => setState(() => _lines.removeAt(index)),
            ),
```

Replace the `_scanAndAddLine` method and add `_addOrMergeProduct`/`_openProductPicker` alongside it:

```dart
  Future<void> _scanAndAddLine(String companyId) async {
    final scanner = ref.read(barcodeScannerServiceProvider);
    final barcode = await scanner.scan(context);
    if (barcode == null) return;

    try {
      final result = await ref.read(searchProductsUsecaseProvider)(
        companyId: companyId,
        searchString: barcode,
        searchKey: 3,
        size: 1,
      );
      if (result.items.isEmpty) {
        setState(() => _errorMessage = 'No product found for barcode $barcode');
        return;
      }

      setState(() => _errorMessage = null);
      _addOrMergeProduct(result.items.first);
    } catch (error) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Failed to look up product: $error');
    }
  }

  void _openProductPicker(String companyId) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProductPickerPage(companyId: companyId, onProductSelected: _addOrMergeProduct),
      ),
    );
  }

  /// A product is uniquely identified by (productTypeCode, productCode) —
  /// the same composite key `BarcodeScanLineEntry` uses for its list item
  /// `ValueKey`s. If this product is already in `_lines`, bump its qty
  /// instead of appending a second line: appending would create two
  /// `StockCountLine`s with an identical `ValueKey`, which Flutter's list
  /// reconciliation (used by the `Column` `BarcodeScanLineEntry` renders
  /// into) rejects as a duplicate sibling key. Merging also matches real
  /// usage — rescanning or re-picking the same item expects the qty to go
  /// up, not a second row for the same product. Shared by both the barcode
  /// scan path and the product picker's `onProductSelected` callback, so
  /// both drive identical behavior.
  void _addOrMergeProduct(Product product) {
    setState(() {
      final existingIndex = _lines.indexWhere(
        (line) => line.productTypeCode == product.productTypeCode && line.productCode == product.productCode,
      );
      if (existingIndex != -1) {
        final existing = _lines[existingIndex];
        _lines[existingIndex] = StockCountLine(
          productCode: existing.productCode,
          productTypeCode: existing.productTypeCode,
          productTitle: existing.productTitle,
          priceWithGst: existing.priceWithGst,
          cost: existing.cost,
          countQty: existing.countQty + 1,
        );
      } else {
        _lines.add(StockCountLine(
          productCode: product.productCode,
          productTypeCode: product.productTypeCode,
          productTitle: product.productTitle,
          priceWithGst: product.priceWithGst,
          cost: product.cost,
          countQty: 1,
        ));
      }
    });
  }
```

- [ ] **Step 3: Update the existing test file**

In `dtsretail_app/test/features/stock_count/presentation/stock_count_form_page_test.dart`:

Update the button-text assertion in `'edit mode blocks editing a count that is no longer OPEN'` (the label shortened from `'Scan barcode to add line'` to `'Scan barcode'`):

```dart
      expect(find.text('Save'), findsNothing);
      expect(find.text('Scan barcode'), findsNothing);
      expect(fakeRepo.updateCalls, isEmpty);
```

Update the two scan-button taps in `'scanning the same product twice merges into one line instead of duplicating it'`:

```dart
      // First scan adds a new line with qty 1.
      await tester.tap(find.text('Scan barcode'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Scanned Product'), findsOneWidget);
      expect(find.text('1.0'), findsOneWidget);

      // Second scan of the same barcode/product must merge into the existing
      // line (qty -> 2) rather than adding a second ListTile with the same
      // ValueKey (productTypeCode_productCode), which would otherwise throw
      // a duplicate GlobalKey/duplicate-key FlutterError during reconciliation.
      await tester.tap(find.text('Scan barcode'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Scanned Product'), findsOneWidget);
      expect(find.text('2.0'), findsOneWidget);
```

Add a new test, in the same `group('StockCountFormPage', () { ... })` block, right after the scan-merge test, proving the picker path drives the exact same merge logic:

```dart
    testWidgets('picking the same product twice via the picker merges into one line', (tester) async {
      final fakeRepo = _FakeStockCountRepository({});
      final fakeProductRepo = _FakeProductRepository(_scannedProduct);
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            stockCountRepositoryProvider.overrideWithValue(fakeRepo),
            productRepositoryProvider.overrideWithValue(fakeProductRepo),
            authStateProvider.overrideWith((ref) => _FakeAuthStateNotifier(_authenticatedState(), _ReadOnlyRef(container))),
          ],
          child: const MaterialApp(home: StockCountFormPage(whseCode: 'BBPOS')),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Search product'));
      await tester.pumpAndSettle();

      // The picker's search resolves to the same fixed product regardless
      // of search string (see _FakeProductRepository above), so any text
      // is enough to bring up a result to tap.
      await tester.enterText(find.byType(TextField), 'anything');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Scanned Product').first);
      await tester.pump();
      expect(tester.takeException(), isNull);

      // Tap the same result again — merges into the same line (qty -> 2)
      // instead of duplicating it, exercising the shared _addOrMergeProduct
      // path from the picker side rather than the scan side.
      await tester.tap(find.text('Scanned Product').first);
      await tester.pump();
      expect(tester.takeException(), isNull);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.text('Scanned Product'), findsOneWidget);
      expect(find.text('2.0'), findsOneWidget);
    });
```

- [ ] **Step 4: Run the test file to verify it passes, then the full suite**

```bash
flutter test test/features/stock_count/presentation/stock_count_form_page_test.dart
flutter test
flutter analyze
```

Expected: `00:0X +6: All tests passed!` for the focused file (5 existing + 1 new), then a fully green full suite, `flutter analyze` clean.

- [ ] **Step 5: Commit**

```bash
git add lib/features/stock_count/presentation/widgets/barcode_scan_line_entry.dart lib/features/stock_count/presentation/pages/stock_count_form_page.dart test/features/stock_count/presentation/stock_count_form_page_test.dart
git commit -m "Wire ProductPickerPage into Stock Count's item entry, sharing merge logic with barcode scanning"
```

---

## Task 5: Manual verification against the running app

**Files:** None (verification only).

- [ ] **Step 1: Run the full suite one more time**

```bash
flutter test
flutter analyze
```

Expected: all tests pass, no analyzer issues beyond the pre-existing baseline.

- [ ] **Step 2: Run the app**

```bash
flutter run
```

- [ ] **Step 3: Visually verify the new Search button**

Open Stock Counts, start a new count (or edit an OPEN one). Confirm the form now shows two buttons side by side: "Scan barcode" and "Search product". Confirm "Scan barcode" still works exactly as before.

- [ ] **Step 4: Visually verify the picker**

Tap "Search product". Confirm a full-screen picker opens with a search field and a search-key dropdown (Any/Code/Barcode/Title). Type a query — confirm results appear as compact list cards (image, title, code, barcode, qty on hand) after the debounce. Change the search-key dropdown — confirm results re-query. Scroll through a long result set — confirm more results load near the bottom with no visible stutter. Tap a result — confirm a "Added: {title}" snackbar appears, the app bar shows "1 added", and the picker stays open (does not navigate back). Tap the same result again — confirm the counter becomes "2 added". Search for something with no matches — confirm the empty state appears.

- [ ] **Step 5: Visually verify the round trip back to the form**

Tap the picker's back button. Confirm the form now shows the line(s) added while the picker was open, with the correct merged quantity (2, from tapping the same result twice in Step 4). Confirm the qty field and delete button on that line still work as before.

No commit for this task — it's verification only, not a code change.
