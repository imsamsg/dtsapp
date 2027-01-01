import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/widgets/app_error_view.dart';
import '../../../shared/warehouse/current_warehouse.dart';
import '../../../shared/warehouse/warehouse.dart';
import '../../../shared/warehouse/warehouse_providers.dart';
import '../../../shared/widgets/app_components.dart';
import '../../../shared/widgets/grouped_list.dart';
import '../../product/domain/entities/product.dart';
import '../../product/presentation/providers/product_insights_providers.dart' show ProductKey;
import '../../product/presentation/widgets/product_image.dart';
import '../../stock_balance/domain/stock_balance.dart';
import '../../stock_balance/domain/stock_history.dart';
import '../../stock_balance/presentation/stock_balance_providers.dart';
import '../../stock_balance/presentation/stock_item_view.dart';
import '../domain/quick_add.dart';
import 'quick_add_flow.dart';

/// Balances and transactions over the page, three quarters of the screen wide.
Future<void> showStockPanel(BuildContext context, Product product, {bool onProductPage = false}) {
  final host = Navigator.of(context, rootNavigator: true).context;
  return showGeneralDialog<void>(
    context: host,
    barrierDismissible: true,
    barrierLabel: 'Close stock panel',
    barrierColor: Colors.black45,
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (_, _, _) => Align(
      alignment: Alignment.centerRight,
      child: StockPanel(product: product, host: host, onProductPage: onProductPage),
    ),
    transitionBuilder: (_, animation, _, child) => SlideTransition(
      position: Tween(
        begin: const Offset(.75, 0),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
      child: child,
    ),
  );
}

class StockPanel extends ConsumerStatefulWidget {
  const StockPanel({super.key, required this.product, required this.host, this.onProductPage = false});

  final Product product;

  /// The page under the panel, for what opens after it closes.
  final BuildContext host;
  final bool onProductPage;

  @override
  ConsumerState<StockPanel> createState() => _StockPanelState();
}

class _StockPanelState extends ConsumerState<StockPanel> {
  static const _page = 30;

  int _tab = 0;
  StockPeriod _period = StockPeriod.month;

  /// Null for all warehouses. Of this panel only.
  late String? _warehouse = ref.read(currentWarehouseProvider);
  StockEntryGroup? _group;
  int _shown = _page;
  double _drag = 0;

  Product get _product => widget.product;

  ProductKey get _key => (
    companyId: _product.companyId,
    productTypeCode: _product.productTypeCode,
    productCode: _product.productCode,
  );

  void _close() => Navigator.of(context).pop();

  void _openProduct() {
    final router = GoRouter.of(widget.host);
    _close();
    router.push('/products/${_product.companyId}/${_product.productTypeCode}/${_product.productCode}');
  }

  void _quickAdd() {
    _close();
    startQuickAdd(widget.host, _product);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final item = ref.watch(stockItemProvider(_key));
    final warehouses = activeWarehouses(ref.watch(warehousesProvider(_product.companyId)).valueOrNull ?? const []);
    // A switched-off warehouse cannot be the filter.
    final warehouse = warehouses.any((w) => w.code == _warehouse) ? _warehouse : null;
    return GestureDetector(
      onHorizontalDragUpdate: (d) => setState(() => _drag = (_drag + d.delta.dx).clamp(0, double.infinity)),
      onHorizontalDragEnd: (d) {
        if (_drag > 80 || (d.primaryVelocity ?? 0) > 400) {
          _close();
        } else {
          setState(() => _drag = 0);
        }
      },
      child: Transform.translate(
        offset: Offset(_drag, 0),
        child: SizedBox(
          key: const Key('stock_panel'),
          width: MediaQuery.sizeOf(context).width * .75,
          height: double.infinity,
          child: Material(
            color: t.surface,
            elevation: 12,
            child: SafeArea(
              left: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _header(t),
                  const Divider(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                    child: SegmentedTabs(
                      labels: const ['Balance', 'Transactions'],
                      selected: _tab,
                      onChanged: (tab) => setState(() => _tab = tab),
                    ),
                  ),
                  Expanded(
                    child: item.when(
                      data: (item) => _body(item, warehouses, warehouse),
                      loading: () => const Center(child: CircularProgressIndicator()),
                      error: (error, _) => AppErrorView(
                        title: "Couldn't load stock",
                        message: error is ApiException ? error.message : 'Please try again.',
                        onRetry: () => ref.invalidate(stockItemProvider(_key)),
                      ),
                    ),
                  ),
                  const Divider(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                    child: Row(
                      children: [
                        if (!widget.onProductPage) ...[
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _openProduct,
                              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6)),
                              child: _button(Icons.open_in_new_rounded, 'Product'),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          child: FilledButton(
                            onPressed: _quickAdd,
                            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6)),
                            child: _button(Icons.add_box_outlined, 'Quick Add'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _button(IconData icon, String label) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Row(children: [Icon(icon, size: 18), const SizedBox(width: 6), Text(label)]),
  );

  Widget _header(AppTokens t) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 40,
          height: 54,
          child: ProductImage(
            imageUrl: _product.imageUrl,
            heroTag: '${_product.heroTag}-panel',
            borderRadius: 5,
            fallbackIconSize: 18,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _product.productTitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13.5, height: 1.25, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 3),
              Text(
                '# ${_product.productCode} · ${_product.productTypeCode}',
                style: TextStyle(color: t.muted, fontSize: 11.5),
              ),
            ],
          ),
        ),
        IconButton(tooltip: 'Close', onPressed: _close, icon: Icon(Icons.close_rounded, color: t.muted)),
      ],
    ),
  );

  Widget _body(StockItem item, List<Warehouse> warehouses, String? warehouse) {
    final entries = ref.watch(stockEntriesProvider(_key));
    final all = entries.valueOrNull;
    final mine = all == null
        ? const <StockEntry>[]
        : warehouse == null
        ? all
        : all.where((e) => e.line.warehouse == warehouse).toList();
    final waiting = entries.when<Widget?>(
      data: (_) => null,
      loading: () => const Padding(padding: EdgeInsets.all(12), child: LinearProgressIndicator()),
      error: (error, _) => Column(
        children: [
          Text(error is ApiException ? error.message : "Couldn't load the transactions.", textAlign: TextAlign.center),
          TextButton(onPressed: () => ref.invalidate(stockEntriesProvider(_key)), child: const Text('Retry')),
        ],
      ),
    );
    final today = ref.watch(stockTodayProvider);
    return ListView(
      key: ValueKey(_tab),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
      children: _tab == 0
          ? _balance(item, warehouses, warehouse, mine, waiting, today)
          : _transactions(item, warehouse, mine, waiting, today),
    );
  }

  List<Widget> _balance(
    StockItem item,
    List<Warehouse> warehouses,
    String? warehouse,
    List<StockEntry> mine,
    Widget? waiting,
    DateTime today,
  ) {
    final t = context.tokens;
    final recent = mine.take(4).toList();
    final rows = <(String?, String, int)>[
      (null, 'All warehouses', item.total.onHand),
      for (final w in warehouses) (w.code, '${w.code} · ${w.description}', item.figures(w.code).onHand),
    ];
    return [
      waiting ??
          StockSlotRow(
            slot: StockTimeline(
              entries: mine,
              onHand: item.figures(warehouse).onHand,
              period: _period,
              today: today,
            ).total,
          ),
      const SizedBox(height: 14),
      Row(
        children: [
          Expanded(child: Text('By warehouse', style: Theme.of(context).textTheme.titleSmall)),
          PopupMenuButton<StockPeriod>(
            tooltip: 'Period',
            initialValue: _period,
            onSelected: (period) => setState(() => _period = period),
            itemBuilder: (_) => [
              for (final period in StockPeriod.values) PopupMenuItem(value: period, child: Text(period.label)),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_period.label, style: TextStyle(color: t.primary, fontSize: 12.5, fontWeight: FontWeight.w700)),
                  Icon(Icons.arrow_drop_down_rounded, size: 18, color: t.primary),
                ],
              ),
            ),
          ),
        ],
      ),
      GroupedRows(
        itemCount: rows.length,
        itemBuilder: (_, i, place) {
          final (code, label, qty) = rows[i];
          return GroupedRow(
            first: place.first,
            last: place.last,
            color: code == warehouse ? t.tint : null,
            onTap: () => setState(() {
              _warehouse = code;
              _shown = _page;
            }),
            child: Semantics(
              selected: code == warehouse,
              child: Row(
                children: [
                  Expanded(child: Text(label, style: const TextStyle(fontSize: 13))),
                  Text('$qty', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                ],
              ),
            ),
          );
        },
      ),
      const SizedBox(height: 14),
      Row(
        children: [
          Expanded(
            child: Text(
              'Recent transactions',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          TextButton(onPressed: () => setState(() => _tab = 1), child: const Text('See all')),
        ],
      ),
      if (waiting == null && recent.isEmpty) const Text('No transactions here yet.'),
      GroupedRows(
        itemCount: recent.length,
        itemBuilder: (rowContext, i, place) => StockEntryRow(
          entry: recent[i],
          place: place,
          oneWarehouse: warehouse != null,
          onTap: () => showStockEntry(rowContext, recent[i], item.title),
        ),
      ),
    ];
  }

  List<Widget> _transactions(
    StockItem item,
    String? warehouse,
    List<StockEntry> mine,
    Widget? waiting,
    DateTime today,
  ) {
    final listed = _group == null ? mine : mine.where((e) => _group!.types.contains(e.line.type)).toList();
    return [
      StockGroupChips(
        selected: _group,
        onSelected: (group) => setState(() {
          _group = group;
          _shown = _page;
        }),
      ),
      ?waiting,
      if (waiting == null && listed.isEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 28),
          child: Text('No transactions here yet.', textAlign: TextAlign.center),
        ),
      ...stockDayGroups(
        context,
        listed.take(_shown).toList(),
        today: today,
        title: item.title,
        oneWarehouse: warehouse != null,
      ),
      if (listed.length > _shown)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: TintedButton(
            label: 'Show older (${listed.length - _shown} more)',
            icon: Icons.expand_more_rounded,
            height: 44,
            onPressed: () => setState(() => _shown += _page),
          ),
        ),
    ];
  }
}
