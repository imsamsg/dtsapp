import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme/app_theme.dart';
import '../../core/api/api_exception.dart';
import '../../core/services/barcode_scanner_service.dart';
import '../../core/storage/recent_searches_storage.dart';
import '../../shared/widgets/app_components.dart';
import '../../shared/widgets/app_page_scaffold.dart';
import '../../shared/widgets/empty_results_view.dart';
import '../../shared/widgets/grouped_list.dart';
import '../authentication/presentation/providers/auth_providers.dart';
import '../quick_add/presentation/quick_add_doc_button.dart';
import '../product/domain/entities/product.dart';
import '../product/presentation/providers/product_providers.dart';
import '../product/presentation/widgets/product_row.dart';
import '../stock_count/domain/entities/stock_count.dart';
import '../stock_count/presentation/providers/stock_count_providers.dart';
import '../stock_count/presentation/widgets/stock_count_card.dart';
import '../stock_pick/domain/entities/stock_pick.dart';
import '../stock_pick/presentation/providers/stock_pick_providers.dart';
import '../stock_pick/presentation/widgets/stock_pick_card.dart';

/// What one search looks in: products of the company, and picks and counts of
/// the branch.
typedef GlobalSearchQuery = ({String companyId, String branchId, String text});

/// How many of each kind one search loads. "All" shows the first few of each.
const _pageSize = 20;
const _previewSize = 3;

final globalProductSearchProvider = FutureProvider.autoDispose.family<ProductSearchResult, GlobalSearchQuery>(
  (ref, q) {
    // Fetch again after a product is saved, so the results show its new details.
    ref.watch(productSavedProvider);
    return ref.watch(searchProductsUsecaseProvider)(companyId: q.companyId, searchString: q.text, size: _pageSize);
  },
);

final globalPickSearchProvider = FutureProvider.autoDispose.family<StockPickSearchResult, GlobalSearchQuery>(
  (ref, q) => ref.watch(searchStockPicksUsecaseProvider)(
    companyId: q.companyId,
    branchId: q.branchId,
    search: q.text,
    size: _pageSize,
  ),
);

final globalCountSearchProvider = FutureProvider.autoDispose.family<StockCountSearchResult, GlobalSearchQuery>(
  (ref, q) => ref.watch(searchStockCountsUsecaseProvider)(
    companyId: q.companyId,
    branchId: q.branchId,
    search: q.text,
    size: _pageSize,
  ),
);

enum SearchScope {
  all('All', 'All'),
  products('Products', 'Products'),
  picks('Stock picks', 'Picks'),
  counts('Stock counts', 'Counts');

  const SearchScope(this.label, this.chip);
  final String label;

  /// Shorter, so all four chips fit on a phone.
  final String chip;
}

/// The box on the main screen that opens [GlobalSearchPage]. It looks like a
/// search field, so it is found where people expect one. Scanning is on the
/// bottom bar already; the page itself has its own scan button.
class GlobalSearchBar extends StatelessWidget {
  const GlobalSearchBar({super.key});

  static const hint = 'Search products, picks, counts';

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      button: true,
      label: hint,
      child: Material(
        color: t.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.control),
          side: BorderSide(color: t.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('global-search-bar'),
          onTap: () => context.push(GlobalSearchPage.path),
          child: SizedBox(
            height: 48,
            child: Row(
              children: [
                const SizedBox(width: 12),
                Icon(Icons.search_rounded, color: t.muted),
                const SizedBox(width: 10),
                Expanded(
                  child: ExcludeSemantics(
                    child: Text(
                      hint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: t.muted, fontSize: 14),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One box that finds products (title, code or barcode), stock picks and stock
/// counts (part of the document number).
class GlobalSearchPage extends ConsumerStatefulWidget {
  const GlobalSearchPage({super.key, this.initialText, this.scanned = false, this.initialScope = SearchScope.all});

  static const path = '/search';

  final String? initialText;

  /// The text came from the scanner: a single product found opens at once.
  final bool scanned;

  /// The kind shown first, such as stock picks for "open stock pick 12".
  final SearchScope initialScope;

  @override
  ConsumerState<GlobalSearchPage> createState() => _GlobalSearchPageState();
}

class _GlobalSearchPageState extends ConsumerState<GlobalSearchPage> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  Timer? _debounce;
  String _text = '';
  late SearchScope _scope = widget.initialScope;
  bool _openScanned = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialText?.trim() ?? '';
    if (initial.isNotEmpty) {
      _controller.text = initial;
      _text = initial;
      _openScanned = widget.scanned;
      WidgetsBinding.instance.addPostFrameCallback((_) => _remember(initial));
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focus.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    setState(() {}); // Shows or hides the clear button.
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () => _submit(value, remember: false));
  }

  void _submit(String value, {bool remember = true}) {
    _debounce?.cancel();
    final text = value.trim();
    if (text != _text) setState(() => _text = text);
    if (remember) _remember(text);
  }

  void _remember(String text) {
    if (text.isEmpty || !mounted) return;
    ref.read(recentSearchesStorageProvider).whenData((storage) => storage.add('global', text));
  }

  void _useTerm(String term) {
    _controller.text = term;
    _submit(term);
    _focus.unfocus();
  }

  Future<void> _scan() async {
    final code = await ref.read(barcodeScannerServiceProvider).scan(context);
    if (code == null || code.trim().isEmpty || !mounted) return;
    _controller.text = code.trim();
    setState(() => _openScanned = true);
    _submit(code);
  }

  void _openProduct(Product p) {
    _remember(_text);
    context.push('/products/${p.companyId}/${p.productTypeCode}/${p.productCode}');
  }

  void _openPick(StockPick p) {
    _remember(_text);
    context.push('/stock-picks/${p.companyId}/${p.branchId}/${p.stockPickId}');
  }

  void _openCount(StockCount c) {
    _remember(_text);
    context.push('/stock-counts/${c.companyId}/${c.branchId}/${c.stockcntId}');
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    if (authState is! AuthAuthenticated) return const SizedBox.shrink();
    final session = authState.session;
    final query = (companyId: session.companyId, branchId: session.branchId, text: _text);
    final t = context.tokens;

    // A scanned barcode that finds exactly one product opens it.
    if (_text.isNotEmpty) {
      ref.listen(globalProductSearchProvider(query), (_, next) {
        final items = next.asData?.value.items;
        if (items == null || !_openScanned) return;
        _openScanned = false;
        if (items.length == 1) _openProduct(items.single);
      });
    }

    return AppPageScaffold(
      currentPath: GlobalSearchPage.path,
      title: 'Search',
      showBack: true,
      floatingActionButton: const QuickAddDocButton(),
      floatingActionButtonLocation: quickAddTabLocation,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
            child: TextField(
              key: const Key('global-search-field'),
              controller: _controller,
              focusNode: _focus,
              onChanged: _onChanged,
              onSubmitted: _submit,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Product, barcode or doc no.',
                prefixIcon: Icon(Icons.search_rounded, color: t.muted),
                suffixIcon: _controller.text.isNotEmpty
                    ? IconButton(
                        tooltip: 'Clear search',
                        icon: Icon(Icons.close_rounded, color: t.primary),
                        onPressed: () {
                          _controller.clear();
                          _submit('', remember: false);
                          _focus.requestFocus();
                        },
                      )
                    : IconButton(
                        tooltip: 'Scan barcode',
                        icon: Icon(Icons.qr_code_scanner_rounded, color: t.primary),
                        onPressed: _scan,
                      ),
              ),
            ),
          ),
          _ScopeChips(
            selected: _scope,
            counts: _text.isEmpty ? null : _totals(query),
            onSelected: (scope) => setState(() => _scope = scope),
          ),
          Expanded(child: _text.isEmpty ? _recent() : _results(query)),
        ],
      ),
    );
  }

  Map<SearchScope, int?> _totals(GlobalSearchQuery q) => {
    SearchScope.products: ref.watch(globalProductSearchProvider(q)).asData?.value.totalElements,
    SearchScope.picks: ref.watch(globalPickSearchProvider(q)).asData?.value.totalElements,
    SearchScope.counts: ref.watch(globalCountSearchProvider(q)).asData?.value.totalElements,
  };

  Widget _recent() {
    final storage = ref.watch(recentSearchesStorageProvider).asData?.value;
    if (storage == null) return const SizedBox.shrink();
    return FutureBuilder<List<String>>(
      future: storage.read('global'),
      builder: (context, snapshot) {
        final terms = snapshot.data ?? const [];
        if (terms.isEmpty) {
          return const EmptyResultsView(
            icon: Icons.manage_search_rounded,
            title: 'Search everything',
            message:
                'Type a product title, code or barcode, or part of a pick or count number. '
                'You can also scan a barcode.',
          );
        }
        return GroupedListView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 20),
          header: const Padding(padding: EdgeInsets.only(left: 2, bottom: 8), child: SectionHeading('Recent searches')),
          itemCount: terms.length,
          itemBuilder: (_, index, place) => LinkRow(
            label: terms[index],
            place: place,
            icon: Icons.history_rounded,
            onTap: () => _useTerm(terms[index]),
          ),
        );
      },
    );
  }

  Widget _results(GlobalSearchQuery q) {
    final products = ref.watch(globalProductSearchProvider(q));
    final picks = ref.watch(globalPickSearchProvider(q));
    final counts = ref.watch(globalCountSearchProvider(q));
    final all = _scope == SearchScope.all;
    final limit = all ? _previewSize : _pageSize;

    final sections = <Widget>[
      if (all || _scope == SearchScope.products)
        _Section<Product>(
          scope: SearchScope.products,
          result: products.whenData((r) => (r.items, r.totalElements)),
          limit: limit,
          showEmpty: !all,
          onMore: all
              ? () => setState(() => _scope = SearchScope.products)
              : () => context.push(Uri(path: '/products', queryParameters: {'barcode': q.text}).toString()),
          moreLabel: all ? null : 'Open in Products',
          row: (p, place) => ProductRow(product: p, place: place, onTap: () => _openProduct(p), stockButton: true),
        ),
      if (all || _scope == SearchScope.picks)
        _Section<StockPick>(
          scope: SearchScope.picks,
          result: picks.whenData((r) => (r.items, r.totalElements)),
          limit: limit,
          showEmpty: !all,
          onMore: all ? () => setState(() => _scope = SearchScope.picks) : null,
          row: (p, place) => StockPickCard(stockPick: p, place: place, onTap: () => _openPick(p)),
        ),
      if (all || _scope == SearchScope.counts)
        _Section<StockCount>(
          scope: SearchScope.counts,
          result: counts.whenData((r) => (r.items, r.totalElements)),
          limit: limit,
          showEmpty: !all,
          onMore: all ? () => setState(() => _scope = SearchScope.counts) : null,
          row: (c, place) => StockCountCard(stockCount: c, place: place, onTap: () => _openCount(c)),
        ),
    ];

    final nothing =
        [products, picks, counts].every((r) => r.hasValue && !r.isLoading) &&
        (products.value?.items.isEmpty ?? true) &&
        (picks.value?.items.isEmpty ?? true) &&
        (counts.value?.items.isEmpty ?? true);
    if (all && nothing) {
      return EmptyResultsView(
        icon: Icons.search_off_rounded,
        title: 'Nothing found for "${q.text}"',
        message: 'Products match on title, code or barcode. Picks and counts match on their number.',
      );
    }

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(globalProductSearchProvider(q));
        ref.invalidate(globalPickSearchProvider(q));
        ref.invalidate(globalCountSearchProvider(q));
      },
      child: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(12, 4, 12, 20),
        children: sections,
      ),
    );
  }
}

/// All, Products, Stock picks, Stock counts, each with how many it found.
class _ScopeChips extends StatelessWidget {
  const _ScopeChips({required this.selected, required this.counts, required this.onSelected});

  final SearchScope selected;
  final Map<SearchScope, int?>? counts;
  final ValueChanged<SearchScope> onSelected;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        children: [
          for (final scope in SearchScope.values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                key: Key('search-scope-${scope.name}'),
                selected: scope == selected,
                showCheckmark: false,
                onSelected: (_) => onSelected(scope),
                label: Text(_label(scope)),
                labelStyle: TextStyle(
                  color: scope == selected ? Colors.white : t.primary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
                selectedColor: t.fill,
                backgroundColor: t.tint,
                side: BorderSide.none,
                shape: const StadiumBorder(),
              ),
            ),
        ],
      ),
    );
  }

  String _label(SearchScope scope) {
    final n = counts?[scope];
    return n == null ? scope.chip : '${scope.chip} $n';
  }
}

/// One kind of result: a heading with how many were found, then the rows.
class _Section<T> extends StatelessWidget {
  const _Section({
    required this.scope,
    required this.result,
    required this.limit,
    required this.showEmpty,
    required this.row,
    this.onMore,
    this.moreLabel,
  });

  final SearchScope scope;
  final AsyncValue<(List<T>, int)> result;
  final int limit;

  /// Says "none found" instead of hiding the section.
  final bool showEmpty;
  final Widget Function(T item, RowPlace place) row;
  final VoidCallback? onMore;
  final String? moreLabel;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return result.when(
      skipLoadingOnReload: false,
      loading: () => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(padding: const EdgeInsets.fromLTRB(2, 2, 2, 8), child: SectionHeading(scope.label)),
            const LinearProgressIndicator(minHeight: 2),
          ],
        ),
      ),
      error: (error, _) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: BannerCard(
          tone: AppTone.warning,
          icon: Icons.cloud_off_rounded,
          title: "Couldn't search ${scope.label.toLowerCase()}",
          message: error is ApiException ? error.message : 'Pull down to try again.',
        ),
      ),
      data: (data) {
        final (items, total) = data;
        if (items.isEmpty) {
          if (!showEmpty) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(top: 40),
            child: EmptyResultsView(
              icon: Icons.search_off_rounded,
              title: 'No ${scope.label.toLowerCase()} found',
              message: scope == SearchScope.products
                  ? 'Products match on title, code or barcode.'
                  : 'Type part of the document number${scope == SearchScope.picks ? ', such as IP2026' : ''}.',
            ),
          );
        }
        final shown = items.take(limit).toList();
        final more = total > shown.length;
        return Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 2, 2, 8),
                child: SectionHeading(
                  '${scope.label} · $total',
                  trailing: onMore != null && (more || moreLabel != null) ? (moreLabel ?? 'See all') : null,
                  onTrailingTap: onMore,
                ),
              ),
              GroupedRows(itemCount: shown.length, itemBuilder: (_, i, place) => row(shown[i], place)),
              if (more && onMore == null)
                Padding(
                  padding: const EdgeInsets.only(top: 8, left: 2),
                  child: Text(
                    'Latest ${shown.length} of $total shown. Type more of the number to narrow it down.',
                    style: TextStyle(color: t.muted, fontSize: 12),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
