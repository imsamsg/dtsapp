import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/warehouse/current_warehouse.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../domain/entities/product_insights.dart';
import '../providers/product_insights_providers.dart';
import 'product_tabs.dart';

class ProductStockTab extends ConsumerStatefulWidget {
  const ProductStockTab({super.key, required this.productKey});

  final ProductKey productKey;

  @override
  ConsumerState<ProductStockTab> createState() => _ProductStockTabState();
}

class _ProductStockTabState extends ConsumerState<ProductStockTab> {
  static const _columns = 4;
  static const _gap = 8.0;

  int _filter = 0;

  @override
  Widget build(BuildContext context) {
    final provider = productStockProvider(widget.productKey);
    return TabContent(
      value: ref.watch(provider),
      onRetry: () => ref.invalidate(provider),
      builder: (stock) {
        final all = stock.warehouses;
        final inStock = all.where((w) => w.onHand > 0).toList();
        final alerts = all.where((w) => w.isAlert).toList();
        final shown = [all, inStock, alerts][_filter];
        final current = ref.watch(currentWarehouseProvider);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TabHeading(
              icon: Icons.warehouse_outlined,
              title: 'Stock balance: ${stock.totalOnHand}',
              caption: 'Tap a warehouse to use it, again for all',
              trailing: IconButton(
                tooltip: 'Refresh stock',
                icon: Icon(Icons.refresh_rounded, color: context.tokens.primary),
                onPressed: () => ref.invalidate(provider),
              ),
            ),
            const SizedBox(height: 10),
            SegmentedTabs(
              labels: ['All (${all.length})', 'In stock (${inStock.length})', 'Alert (${alerts.length})'],
              selected: _filter,
              onChanged: (index) => setState(() => _filter = index),
            ),
            const SizedBox(height: 14),
            if (shown.isEmpty) const TabEmpty('No warehouses to show here.'),
            LayoutBuilder(
              builder: (context, constraints) {
                final width = (constraints.maxWidth - _gap * (_columns - 1)) / _columns;
                return Wrap(
                  spacing: _gap,
                  runSpacing: 12,
                  children: [
                    for (final warehouse in shown)
                      SizedBox(
                        width: width.floorToDouble(),
                        child: _WarehouseTile(
                          warehouse: warehouse,
                          selected: warehouse.code == current,
                          onTap: () => ref.read(currentWarehouseProvider.notifier).state = warehouse.code == current
                              ? null
                              : warehouse.code,
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        );
      },
    );
  }
}

class _WarehouseTile extends StatelessWidget {
  const _WarehouseTile({required this.warehouse, required this.selected, required this.onTap});

  final WarehouseStock warehouse;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final empty = warehouse.onHand == 0 && !warehouse.isAlert;
    final (bg, fg) = warehouse.isAlert
        ? (t.dangerBg, t.dangerFg)
        : empty
        ? (t.surface, t.muted)
        : (t.successBg, t.successFg);
    final radius = BorderRadius.circular(AppRadii.control);
    return Semantics(
      button: true,
      selected: selected,
      child: Tooltip(
        message: warehouse.description,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            Material(
              color: bg,
              shape: RoundedRectangleBorder(
                borderRadius: radius,
                side: BorderSide(
                  color: selected
                      ? AppColors.primaryFill
                      : empty
                      ? t.border
                      : fg.withValues(alpha: .35),
                  width: selected ? 2 : 1,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(4, 12, 4, 10),
                  child: Column(
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            warehouse.code,
                            style: TextStyle(color: empty ? t.text : fg, fontSize: 12.5, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        constraints: const BoxConstraints(minWidth: 34),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: empty ? t.bg : fg,
                          borderRadius: BorderRadius.circular(AppRadii.small),
                        ),
                        child: Text(
                          '${warehouse.onHand}',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: empty ? t.muted : bg, fontSize: 13, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (selected)
              Positioned(
                top: -7,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(color: AppColors.primaryFill, borderRadius: BorderRadius.circular(6)),
                  child: const Text(
                    'ACTIVE',
                    style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
