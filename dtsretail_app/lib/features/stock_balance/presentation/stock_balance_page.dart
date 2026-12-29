import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/services/barcode_scanner_service.dart';
import '../../../core/widgets/app_error_view.dart';
import '../../../shared/warehouse/current_warehouse.dart';
import '../../../shared/widgets/app_components.dart';
import '../../../shared/widgets/app_page_scaffold.dart';
import '../../../shared/widgets/empty_results_view.dart';
import '../../../shared/widgets/grouped_list.dart';
import '../../authentication/presentation/providers/auth_providers.dart';
import '../../notifications/presentation/widgets/alerts_action.dart';
import '../../product/domain/entities/product_filter.dart';
import '../../product/presentation/widgets/product_badge.dart';
import '../../product/presentation/widgets/product_filter_option_sheet.dart';
import '../../product/presentation/widgets/product_image.dart';
import '../domain/stock_balance.dart';
import 'stock_balance_providers.dart';
import 'stock_item_view.dart';

/// Finds products and shows what each warehouse holds of them.
class StockBalancePage extends ConsumerStatefulWidget {
  const StockBalancePage({super.key, this.initialSearch});

  static const path = '/stock-balance';

  final String? initialSearch;

  @override
  ConsumerState<StockBalancePage> createState() => _StockBalancePageState();
}

class _StockBalancePageState extends ConsumerState<StockBalancePage> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  Timer? _debounce;
  String _text = '';
  StockFilter _filter = StockFilter.all;
  StockSort _sort = StockSort.code;
  ProductFilterOption? _type;
  ProductFilterOption? _category;

  /// Open beside the list where there is room. The first one when null or gone.
  String? _open;

  /// From this width a product opens beside the list.
  static const _splitWidth = 900.0;

  @override
  void initState() {
    super.initState();
    _text = widget.initialSearch?.trim() ?? '';
    _search.text = _text;
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  StockQuery? _query() {
    final auth = ref.read(authStateProvider);
    if (auth is! AuthAuthenticated) return null;
    return (
      companyId: auth.session.companyId,
      text: _text,
      filter: _filter,
      sort: _sort,
      productTypeCode: _type?.code,
      categoryCode: _category?.code,
      warehouse: ref.read(currentWarehouseProvider),
    );
  }

  void _onScroll() {
    if (_scroll.position.pixels < _scroll.position.maxScrollExtent - 300) return;
    if (_query() case final query?) ref.read(stockListProvider(query).notifier).loadMore();
  }

  void _setText(String value) {
    _debounce?.cancel();
    if (value.trim() != _text) setState(() => _text = value.trim());
  }

  Future<void> _scan() async {
    final code = await ref.read(barcodeScannerServiceProvider).scan(context);
    if (code == null || !mounted) return;
    _search.text = code;
    _setText(code);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(authStateProvider);
    ref.watch(currentWarehouseProvider);
    final query = _query();
    return AppPageScaffold(
      currentPath: StockBalancePage.path,
      title: 'Stock balance',
      trailing: [alertsAction(context, ref)],
      body: query == null
          ? const SizedBox.shrink()
          : LayoutBuilder(
              builder: (context, constraints) {
                final list = _list(query, split: constraints.maxWidth >= _splitWidth);
                if (constraints.maxWidth < _splitWidth) return list;
                final items = ref.watch(stockListProvider(query).select((s) => s.items));
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(flex: 8, child: list),
                    Expanded(
                      flex: 7,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(4, 10, 12, 12),
                        child: items.isEmpty
                            ? const AppCard(
                                child: EmptyResultsView(
                                  icon: Icons.warehouse_outlined,
                                  message: 'Pick a product to see its stock and transactions.',
                                ),
                              )
                            : AppCard(
                                padding: EdgeInsets.zero,
                                child: StockItemView(
                                  key: ValueKey(_openIn(items).productCode),
                                  product: _openIn(items),
                                ),
                              ),
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }

  ProductBalance _openIn(List<ProductBalance> items) =>
      items.firstWhere((p) => _key(p) == _open, orElse: () => items.first);

  static String _key(ProductBalance p) => '${p.productTypeCode}/${p.productCode}';

  Widget _list(StockQuery query, {required bool split}) {
    final state = ref.watch(stockListProvider(query));
    final t = context.tokens;
    final extra = (_type != null ? 1 : 0) + (_category != null ? 1 : 0);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
          child: Row(
            children: [
              Expanded(
                child: AppSearchField(
                  fieldKey: const Key('stock-search'),
                  controller: _search,
                  hint: 'Title, code or barcode',
                  onChanged: (value) {
                    _debounce?.cancel();
                    _debounce = Timer(const Duration(milliseconds: 400), () => _setText(value));
                  },
                  onSubmitted: _setText,
                  onClear: _text.isEmpty
                      ? null
                      : () {
                          _search.clear();
                          _setText('');
                        },
                ),
              ),
              const SizedBox(width: 8),
              _squareButton(Icons.qr_code_scanner_rounded, 'Scan barcode', _scan, label: 'Scan'),
              const SizedBox(width: 8),
              Badge(
                isLabelVisible: extra > 0,
                label: Text('$extra'),
                backgroundColor: t.fill,
                child: _squareButton(Icons.tune_rounded, 'Filters', _openFilters),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
          child: SegmentedTabs(
            labels: [for (final f in StockFilter.values) f.label],
            selected: _filter.index,
            onChanged: (i) => setState(() => _filter = StockFilter.values[i]),
          ),
        ),
        if (extra > 0) _activeFilters(),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 12, 2),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  state.isLoading || state.error != null
                      ? 'Results'
                      : '${state.total} ${state.total == 1 ? 'product' : 'products'}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              PopupMenuButton<StockSort>(
                tooltip: 'Sort',
                initialValue: _sort,
                onSelected: (sort) => setState(() => _sort = sort),
                itemBuilder: (_) => [for (final s in StockSort.values) PopupMenuItem(value: s, child: Text(s.label))],
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.swap_vert_rounded, size: 18, color: t.primary),
                      const SizedBox(width: 4),
                      Text(
                        _sort.label,
                        style: TextStyle(color: t.primary, fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(child: _results(query, state, split: split)),
      ],
    );
  }

  Widget _results(StockQuery query, StockListState state, {required bool split}) {
    final notifier = ref.read(stockListProvider(query).notifier);
    if (state.error case final error?) {
      return AppErrorView(
        title: "Couldn't load stock",
        message: error is ApiException ? error.message : 'Please try again.',
        onRetry: notifier.refresh,
      );
    }
    if (state.isLoading) {
      return GroupedListView(itemCount: 6, itemBuilder: (_, _, place) => _RowSkeleton(place: place));
    }
    if (state.items.isEmpty) {
      return EmptyResultsView(
        icon: Icons.search_off_rounded,
        title: 'No products found',
        message: _filter == StockFilter.all ? 'Try another word or scan a barcode.' : 'Try another word or filter.',
      );
    }
    final open = split ? _openIn(state.items) : null;
    return RefreshIndicator(
      onRefresh: notifier.refresh,
      child: GroupedListView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
        itemCount: state.items.length,
        itemBuilder: (_, index, place) {
          final product = state.items[index];
          return StockBalanceRow(
            product: product,
            place: place,
            selected: identical(product, open),
            oneWarehouse: query.warehouse != null,
            onTap: () => split
                ? setState(() => _open = _key(product))
                : context.push(
                    '${StockBalancePage.path}/${product.companyId}/${product.productTypeCode}/${product.productCode}',
                    extra: product,
                  ),
          );
        },
        footer: state.isLoadingMore
            ? const Center(
                child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()),
              )
            : null,
      ),
    );
  }

  Widget _squareButton(IconData icon, String tooltip, VoidCallback onTap, {String? label}) {
    final t = context.tokens;
    final style = TextButton.styleFrom(
      backgroundColor: t.tint,
      foregroundColor: t.primary,
      minimumSize: const Size(48, 48),
      padding: EdgeInsets.symmetric(horizontal: label == null ? 0 : 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.control)),
    );
    return Tooltip(
      message: tooltip,
      child: label == null
          ? TextButton(onPressed: onTap, style: style, child: Icon(icon, size: 22))
          : TextButton.icon(
              onPressed: onTap,
              style: style,
              icon: Icon(icon, size: 20),
              label: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
    );
  }

  Widget _activeFilters() {
    final t = context.tokens;
    Widget chip(String label, VoidCallback onDeleted) => Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InputChip(
        label: Text(label),
        labelStyle: TextStyle(color: t.primary, fontSize: 13, fontWeight: FontWeight.w600),
        backgroundColor: t.tint,
        side: BorderSide.none,
        shape: const StadiumBorder(),
        deleteIcon: Icon(Icons.close_rounded, size: 18, color: t.primary),
        deleteButtonTooltipMessage: 'Remove filter',
        onDeleted: onDeleted,
      ),
    );
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
        children: [
          if (_type case final type?) chip('Type: ${type.label}', () => setState(() => _type = null)),
          if (_category case final category?)
            chip('Category: ${category.label}', () => setState(() => _category = null)),
        ],
      ),
    );
  }

  Future<void> _openFilters() async {
    final auth = ref.read(authStateProvider);
    if (auth is! AuthAuthenticated) return;
    final field = await showModalBottomSheet<ProductFilterField>(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 10),
                child: Text('Filter products', style: Theme.of(context).textTheme.titleMedium),
              ),
              GroupedRows(
                itemCount: 2,
                itemBuilder: (context, i, place) {
                  final (field, value) = i == 0
                      ? (ProductFilterField.productType, _type)
                      : (ProductFilterField.category, _category);
                  return LinkRow(
                    label: field.label,
                    value: value?.label ?? 'Any',
                    place: place,
                    onTap: () => Navigator.of(context).pop(field),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
    if (field == null || !mounted) return;
    final choice = await showProductFilterOptions(
      context,
      companyId: auth.session.companyId,
      field: field,
      selected: field == ProductFilterField.productType ? _type : _category,
    );
    if (choice == null || !mounted) return;
    setState(() => field == ProductFilterField.productType ? _type = choice.option : _category = choice.option);
  }
}

/// One product in the list: its cover, codes, total and a chip per warehouse.
class StockBalanceRow extends StatelessWidget {
  const StockBalanceRow({
    super.key,
    required this.product,
    required this.place,
    required this.onTap,
    this.selected = false,
    this.oneWarehouse = false,
  });

  final ProductBalance product;
  final RowPlace place;
  final VoidCallback onTap;
  final bool selected;

  /// The total is then that warehouse's, so the chip would repeat it.
  final bool oneWarehouse;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final tone = stockTone(product.onHand, low: product.isLow);
    final chips = oneWarehouse ? const <WarehouseQty>[] : product.warehousesByInterest;
    return Semantics(
      selected: selected,
      child: GroupedRow(
        first: place.first,
        last: place.last,
        onTap: onTap,
        color: selected ? t.tint : null,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 40,
              height: 56,
              child: ProductImage(
                imageUrl: product.imageUrl,
                heroTag: 'stock-${product.productTypeCode}-${product.productCode}',
                borderRadius: 6,
                fallbackIconSize: 20,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14, height: 1.25, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 3),
                  Wrap(
                    spacing: 10,
                    runSpacing: 2,
                    children: [
                      CodeLabel(icon: CodeLabel.skuIcon, name: 'SKU', value: product.productCode),
                      if (product.barcode.isNotEmpty)
                        CodeLabel(icon: CodeLabel.barcodeIcon, name: 'Barcode', value: product.barcode),
                    ],
                  ),
                  if (chips.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Wrap(spacing: 6, runSpacing: 4, children: [for (final w in chips.take(4)) _WarehouseChip(w)]),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Semantics(
                  label: '${product.onHand} on hand',
                  excludeSemantics: true,
                  child: _QtyBadge(qty: product.onHand, tone: tone),
                ),
                const SizedBox(height: 4),
                Text('${product.available} available', style: TextStyle(color: t.muted, fontSize: 12)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

AppTone stockTone(int qty, {bool low = false}) => qty < 0
    ? AppTone.danger
    : qty == 0
    ? AppTone.danger
    : low
    ? AppTone.warning
    : AppTone.success;

class _QtyBadge extends StatelessWidget {
  const _QtyBadge({required this.qty, required this.tone});

  final int qty;
  final AppTone tone;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = toneColors(context, tone);
    return Container(
      constraints: const BoxConstraints(minWidth: 38),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadii.small)),
      child: Text(
        '$qty',
        textAlign: TextAlign.center,
        style: TextStyle(color: fg, fontSize: 17, fontWeight: FontWeight.w800),
      ),
    );
  }
}

class _WarehouseChip extends StatelessWidget {
  const _WarehouseChip(this.warehouse);

  final WarehouseQty warehouse;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final alert = warehouse.isLow || warehouse.onHand < 0;
    final (bg, fg) = alert
        ? toneColors(context, warehouse.onHand < 0 ? AppTone.danger : AppTone.warning)
        : (t.bg, t.muted);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(5)),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: '${warehouse.code} '),
            TextSpan(
              text: warehouse.isLow ? '${warehouse.onHand} of min ${warehouse.minimum}' : '${warehouse.onHand}',
              style: TextStyle(fontWeight: FontWeight.w800, color: alert ? fg : t.text),
            ),
          ],
        ),
        style: TextStyle(color: fg, fontSize: 11.5, fontWeight: FontWeight.w500),
      ),
    );
  }
}

class _RowSkeleton extends StatelessWidget {
  const _RowSkeleton({required this.place});

  final RowPlace place;

  @override
  Widget build(BuildContext context) => GroupedRow(
    first: place.first,
    last: place.last,
    child: const Row(
      children: [
        SkeletonBox(width: 40, height: 56),
        SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [SkeletonBox(height: 14), SizedBox(height: 8), SkeletonBox(width: 140, height: 11)],
          ),
        ),
        SizedBox(width: 24),
        SkeletonBox(width: 40, height: 28),
      ],
    ),
  );
}
