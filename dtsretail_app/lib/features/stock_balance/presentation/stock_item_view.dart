import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/widgets/app_error_view.dart';
import '../../../shared/warehouse/current_warehouse.dart';
import '../../../shared/widgets/app_components.dart';
import '../../../shared/widgets/grouped_list.dart';
import '../../product/presentation/providers/product_insights_providers.dart' show ProductKey;
import '../../product/presentation/widgets/product_badge.dart';
import '../../product/presentation/widgets/product_image.dart';
import '../domain/stock_balance.dart';
import '../domain/stock_history.dart';
import 'stock_balance_providers.dart';
import 'stock_timeline_chart.dart';

/// One product's stock: totals, warehouses, a timeline and its transactions.
/// Picking a warehouse narrows all of them.
class StockItemView extends ConsumerWidget {
  const StockItemView({super.key, required this.product});

  final ProductBalance product;

  ProductKey get _key =>
      (companyId: product.companyId, productTypeCode: product.productTypeCode, productCode: product.productCode);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = ref.watch(stockItemProvider(_key));
    final warehouse = ref.watch(currentWarehouseProvider);
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(stockItemProvider(_key));
        ref.invalidate(stockEntriesProvider(_key));
        await ref.read(stockEntriesProvider(_key).future).catchError((_) => <StockEntry>[]);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        children: [
          _Header(product: product, item: item.valueOrNull),
          const SizedBox(height: 10),
          ...item.when(
            data: (item) => [
              _Figures(figures: item.figures(warehouse)),
              const SizedBox(height: 16),
              _Warehouses(item: item, selected: warehouse),
              const SizedBox(height: 16),
              _History(productKey: _key, item: item, warehouse: warehouse),
            ],
            loading: () => [
              const SkeletonBox(width: double.infinity, height: 70, radius: AppRadii.card),
              const SizedBox(height: 16),
              const SkeletonBox(width: double.infinity, height: 60, radius: AppRadii.card),
              const SizedBox(height: 16),
              const SkeletonBox(width: double.infinity, height: 260, radius: AppRadii.card),
            ],
            error: (error, _) => [
              SizedBox(
                height: 320,
                child: AppErrorView(
                  title: "Couldn't load stock",
                  message: error is ApiException ? error.message : 'Please try again.',
                  onRetry: () => ref.invalidate(stockItemProvider(_key)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.product, required this.item});

  final ProductBalance product;
  final StockItem? item;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final publisher = item?.publisher ?? '';
    final title = product.title.isNotEmpty ? product.title : item?.title ?? '';
    final barcode = product.barcode.isNotEmpty ? product.barcode : item?.barcode ?? '';
    return AppCard(
      padding: const EdgeInsets.all(10),
      onTap: () => context.push('/products/${product.companyId}/${product.productTypeCode}/${product.productCode}'),
      child: Row(
        children: [
          SizedBox(
            width: 48,
            height: 66,
            child: ProductImage(
              imageUrl: product.imageUrl ?? item?.imageUrl,
              heroTag: 'stock-item-${product.productTypeCode}-${product.productCode}',
              borderRadius: 6,
              fallbackIconSize: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [product.productTypeCode, if (publisher.isNotEmpty) publisher].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: t.muted, fontSize: 12),
                ),
                const SizedBox(height: 2),
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 15.5, height: 1.25, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 3),
                Wrap(
                  spacing: 10,
                  children: [
                    CodeLabel(icon: CodeLabel.skuIcon, name: 'SKU', value: product.productCode),
                    if (barcode.isNotEmpty) CodeLabel(icon: CodeLabel.barcodeIcon, name: 'Barcode', value: barcode),
                  ],
                ),
              ],
            ),
          ),
          Tooltip(
            message: 'Open product',
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: t.tint, borderRadius: BorderRadius.circular(10)),
              child: Icon(Icons.chevron_right_rounded, color: t.primary),
            ),
          ),
        ],
      ),
    );
  }
}

class _Figures extends StatelessWidget {
  const _Figures({required this.figures});

  final StockFigures figures;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    Widget cell(IconData icon, String label, int value, {bool strong = false}) => Expanded(
      child: Semantics(
        label: '$label $value',
        excludeSemantics: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 14, color: t.muted),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(label, maxLines: 1, style: TextStyle(color: t.muted, fontSize: 12)),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              '$value',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: strong ? (value < 0 ? t.dangerFg : t.primary) : t.text,
              ),
            ),
          ],
        ),
      ),
    );
    Widget divider() =>
        Container(width: 1, height: 34, margin: const EdgeInsets.symmetric(horizontal: 10), color: t.border);
    return AppCard(
      child: Row(
        children: [
          cell(Icons.warehouse_outlined, 'On hand', figures.onHand, strong: true),
          divider(),
          cell(Icons.check_rounded, 'Available', figures.available),
          divider(),
          cell(Icons.local_shipping_outlined, 'Incoming', figures.incoming),
        ],
      ),
    );
  }
}

class _Warehouses extends ConsumerWidget {
  const _Warehouses({required this.item, required this.selected});

  final StockItem item;
  final String? selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final tiles = [
      (code: null, label: 'All', figures: item.total),
      for (final MapEntry(:key, :value) in item.warehouses.entries) (code: key, label: key, figures: value),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Heading('Warehouses', hint: 'Tap one to filter'),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            const gap = 8.0;
            final columns = (constraints.maxWidth / 84).floor().clamp(3, 6);
            final width = ((constraints.maxWidth - gap * (columns - 1)) / columns).floorToDouble();
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final tile in tiles)
                  SizedBox(
                    width: width,
                    child: _WarehouseTile(
                      label: tile.label,
                      figures: tile.figures,
                      selected: tile.code == selected,
                      onTap: () => ref.read(currentWarehouseProvider.notifier).state = tile.code,
                    ),
                  ),
              ],
            );
          },
        ),
        if (item.warehouses.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('No warehouse has stocked this product yet.', style: TextStyle(color: t.muted, fontSize: 13)),
          ),
      ],
    );
  }
}

class _WarehouseTile extends StatelessWidget {
  const _WarehouseTile({required this.label, required this.figures, required this.selected, required this.onTap});

  final String label;
  final StockFigures figures;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final alert = figures.onHand < 0 || figures.isLow;
    final (bg, fg) = alert
        ? toneColors(context, figures.onHand < 0 ? AppTone.danger : AppTone.warning)
        : (selected ? t.tint : t.surface, selected ? t.primary : t.text);
    return Semantics(
      button: true,
      selected: selected,
      label: '$label, ${figures.onHand} on hand${figures.isLow ? ', below minimum ${figures.minimum}' : ''}',
      excludeSemantics: true,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.control),
          side: BorderSide(color: selected ? AppColors.primaryFill : t.border, width: selected ? 2 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            child: Column(
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    style: TextStyle(color: selected ? t.primary : t.muted, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${figures.onHand}',
                  style: TextStyle(color: fg, fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.title, {this.hint});

  final String title;
  final String? hint;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
      if (hint != null) Text(hint!, style: TextStyle(color: context.tokens.muted, fontSize: 12)),
    ],
  );
}

/// The timeline and the transactions, which need the product's whole ledger.
class _History extends ConsumerStatefulWidget {
  const _History({required this.productKey, required this.item, required this.warehouse});

  final ProductKey productKey;
  final StockItem item;
  final String? warehouse;

  @override
  ConsumerState<_History> createState() => _HistoryState();
}

class _HistoryState extends ConsumerState<_History> {
  StockPeriod _period = StockPeriod.twoWeeks;
  int? _slot;
  StockEntryGroup? _group;
  int _shown = _page;

  static const _page = 30;

  @override
  void didUpdateWidget(_History old) {
    super.didUpdateWidget(old);
    if (old.warehouse != widget.warehouse) {
      _slot = null;
      _shown = _page;
    }
  }

  @override
  Widget build(BuildContext context) {
    final entries = ref.watch(stockEntriesProvider(widget.productKey));
    return entries.when(
      data: _content,
      loading: () => const SkeletonBox(width: double.infinity, height: 320, radius: AppRadii.card),
      error: (error, _) => AppCard(
        child: Column(
          children: [
            Text(
              error is ApiException ? error.message : "Couldn't load the transactions.",
              textAlign: TextAlign.center,
            ),
            TextButton(
              onPressed: () => ref.invalidate(stockEntriesProvider(widget.productKey)),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(List<StockEntry> all) {
    final warehouse = widget.warehouse;
    final mine = warehouse == null ? all : all.where((e) => e.line.warehouse == warehouse).toList();
    final figures = widget.item.figures(warehouse);
    final timeline = StockTimeline(
      entries: mine,
      onHand: figures.onHand,
      period: _period,
      today: ref.watch(stockTodayProvider),
    );
    final slot = _slot != null && _slot! < timeline.slots.length ? timeline.slots[_slot!] : null;
    final listed = _group == null ? mine : mine.where((e) => _group!.types.contains(e.line.type)).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Heading('Stock timeline', hint: _period.hint),
        const SizedBox(height: 8),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedTabs(
                labels: [for (final p in StockPeriod.values) p.label],
                selected: _period.index,
                onChanged: (i) => setState(() {
                  _period = StockPeriod.values[i];
                  _slot = null;
                }),
              ),
              const SizedBox(height: 12),
              StockSlotRow(slot: slot ?? timeline.total),
              const SizedBox(height: 10),
              StockTimelineChart(
                timeline: timeline,
                selected: slot == null ? null : _slot,
                minimum: warehouse == null ? 0 : figures.minimum,
                onSelect: (i) => setState(() => _slot = i),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _Heading(warehouse == null ? 'Transactions' : 'Transactions in $warehouse', hint: 'Newest first'),
        const SizedBox(height: 8),
        StockGroupChips(
          selected: _group,
          onSelected: (group) => setState(() {
            _group = group;
            _shown = _page;
          }),
        ),
        const SizedBox(height: 4),
        if (listed.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 28),
            child: Text('No transactions here yet.', textAlign: TextAlign.center),
          ),
        ...stockDayGroups(
          context,
          listed.take(_shown).toList(),
          today: ref.read(stockTodayProvider),
          title: widget.item.title,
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
      ],
    );
  }
}

/// [entries] under a heading for each day.
List<Widget> stockDayGroups(
  BuildContext context,
  List<StockEntry> entries, {
  required DateTime today,
  required String title,
  required bool oneWarehouse,
}) {
  final groups = <String, List<StockEntry>>{};
  for (final entry in entries) {
    groups.putIfAbsent(_dayLabel(entry.line.date, today), () => []).add(entry);
  }
  return [
    for (final MapEntry(key: label, value: day) in groups.entries) ...[
      Padding(
        padding: const EdgeInsets.fromLTRB(2, 12, 2, 6),
        child: Text(
          label,
          style: TextStyle(color: context.tokens.muted, fontSize: 12.5, fontWeight: FontWeight.w600),
        ),
      ),
      GroupedRows(
        itemCount: day.length,
        itemBuilder: (context, i, place) => StockEntryRow(
          entry: day[i],
          place: place,
          oneWarehouse: oneWarehouse,
          onTap: () => showStockEntry(context, day[i], title),
        ),
      ),
    ],
  ];
}

/// One transaction in full.
void showStockEntry(BuildContext context, StockEntry entry, String title) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  constraints: const BoxConstraints(maxWidth: 560),
  builder: (_) => _EntrySheet(entry: entry, title: title),
);

String _dayLabel(DateTime? date, DateTime today) {
  if (date == null) return 'No date';
  final day = DateTime(date.year, date.month, date.day);
  final now = DateTime(today.year, today.month, today.day);
  final short = DateFormat('d MMM').format(day);
  if (day == now) return 'Today, $short';
  if (day == now.subtract(const Duration(days: 1))) return 'Yesterday, $short';
  return DateFormat('d MMM yyyy').format(day);
}

/// All, Sales, Receipt, Transfers and Adjusted, to narrow a transaction list.
class StockGroupChips extends StatelessWidget {
  const StockGroupChips({super.key, required this.selected, required this.onSelected});

  final StockEntryGroup? selected;
  final ValueChanged<StockEntryGroup?> onSelected;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final group in [null, ...StockEntryGroup.values])
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(group?.label ?? 'All'),
              selected: group == selected,
              showCheckmark: false,
              onSelected: (_) => onSelected(group),
            ),
          ),
      ],
    ),
  );
}

/// Open, In, Out and Bal of the period or of the slot tapped.
class StockSlotRow extends StatelessWidget {
  const StockSlotRow({super.key, required this.slot});

  final StockSlot slot;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final colors = TimelineColors.of(context);
    Widget key(Widget mark, String label, int value) => Expanded(
      child: Semantics(
        label: '$label $value',
        excludeSemantics: true,
        child: Container(
          padding: const EdgeInsets.only(left: 8),
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: t.border)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  mark,
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(label, maxLines: 1, softWrap: false, style: TextStyle(color: t.muted, fontSize: 11.5)),
                  ),
                ],
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('$value', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ),
      ),
    );
    Widget square(Color color) => Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(slot.label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Row(
          children: [
            key(
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: colors.balance, width: 2),
                ),
              ),
              'Open',
              slot.open,
            ),
            key(square(colors.stockIn), 'In', slot.stockIn),
            key(square(colors.stockOut), 'Out', slot.stockOut),
            key(Container(width: 10, height: 2.5, color: colors.balance), 'Bal', slot.balance),
          ],
        ),
      ],
    );
  }
}

class StockEntryRow extends StatelessWidget {
  const StockEntryRow({super.key, required this.entry, required this.place, required this.oneWarehouse, required this.onTap});

  final StockEntry entry;
  final RowPlace place;
  final bool oneWarehouse;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final line = entry.line;
    final fg = toneColors(context, AppTone.success).$2;
    final where = entry.from != null ? '${entry.from} → ${entry.to}' : (oneWarehouse ? null : line.warehouse);
    return GroupedRow(
      first: place.first,
      last: place.last,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(color: t.tint, borderRadius: BorderRadius.circular(10)),
            child: Icon(_icon(line.type), size: 18, color: t.primary),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(entry.typeLabel, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(
                  [
                    line.documentNo,
                    ?where,
                    if (entry.time case final time?) DateFormat('h:mm a').format(time),
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: t.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                _signed(entry.change),
                style: TextStyle(color: entry.isOut ? t.text : fg, fontSize: 15, fontWeight: FontWeight.w800),
              ),
              Text(
                oneWarehouse ? 'Balance ${entry.after}' : '${line.warehouse} ${entry.after}',
                style: TextStyle(color: t.muted, fontSize: 12),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

String _signed(int value) => value > 0 ? '+$value' : (value < 0 ? '−${-value}' : '0');

IconData _icon(String type) => switch (type) {
  'POS' || 'PS' => Icons.point_of_sale_outlined,
  'SO' || 'CO' => Icons.receipt_long_outlined,
  'SR' || 'CN' || 'PR' || 'RM' => Icons.undo_rounded,
  'PO' || 'PM' || 'RR' => Icons.move_to_inbox_outlined,
  'ST' => Icons.swap_horiz_rounded,
  'SC' || 'CNT' => Icons.fact_check_outlined,
  _ => Icons.tune_rounded,
};

class _EntrySheet extends StatelessWidget {
  const _EntrySheet({required this.entry, required this.title});

  final StockEntry entry;
  final String title;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final line = entry.line;
    final colors = TimelineColors.of(context);
    Widget figure(String label, String value, {Color? color}) => Expanded(
      child: Column(
        children: [
          Text(label, style: TextStyle(color: t.muted, fontSize: 12)),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: color),
          ),
        ],
      ),
    );
    final when = switch ((line.date, entry.time)) {
      (final date?, final time?) => DateFormat(
        'd MMM yyyy, h:mm a',
      ).format(DateTime(date.year, date.month, date.day, time.hour, time.minute)),
      (final date?, null) => DateFormat('d MMM yyyy').format(date),
      _ => '',
    };
    final rows = [
      ('Product', title),
      if (entry.from != null) ...[('From', entry.from!), ('To', entry.to!)] else ('Warehouse', line.warehouse),
      ('Date', when),
      if (line.reference.isNotEmpty && line.reference != line.documentNo) ('Reference', line.reference),
      if (line.enteredBy.isNotEmpty) ('Entered by', line.enteredBy),
    ];
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: t.tint, borderRadius: BorderRadius.circular(12)),
                  child: Icon(_icon(line.type), color: t.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(entry.typeLabel, style: Theme.of(context).textTheme.titleMedium),
                      Text(line.documentNo, style: TextStyle(color: t.muted, fontSize: 13)),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(color: t.bg, borderRadius: BorderRadius.circular(AppRadii.card)),
              child: Row(
                children: [
                  figure('Before', '${entry.before}'),
                  figure(
                    entry.isOut ? 'Moved out' : 'Moved in',
                    _signed(entry.change),
                    color: entry.isOut ? colors.stockOut : colors.stockIn,
                  ),
                  figure('After', '${entry.after}', color: t.primary),
                ],
              ),
            ),
            const SizedBox(height: 8),
            for (final (label, value) in rows) KeyValueRow(label, value),
          ],
        ),
      ),
    );
  }
}
