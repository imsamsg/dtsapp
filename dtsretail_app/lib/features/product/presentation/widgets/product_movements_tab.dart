import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/warehouse/current_warehouse.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../domain/entities/product_insights.dart';
import '../providers/product_insights_providers.dart';
import 'cost_text.dart';
import 'product_tabs.dart';

class ProductMovementsTab extends ConsumerWidget {
  const ProductMovementsTab({super.key, required this.productKey});

  final ProductKey productKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final warehouse = ref.watch(currentWarehouseProvider);
    final provider = productMovementsProvider((product: productKey, warehouse: warehouse));
    return TabContent(
      value: ref.watch(provider),
      onRetry: () => ref.invalidate(provider),
      builder: (movements) => AppCard(
        child: Column(
          children: [
            TabHeading(
              icon: Icons.schedule_rounded,
              title: 'Recent transactions',
              caption: 'Latest stock movements in ${warehouse ?? 'all warehouses'}',
              trailing: StatusPill(label: '${movements.length}', tone: AppTone.info),
            ),
            const SizedBox(height: 14),
            if (movements.isEmpty) const TabEmpty('No stock movements yet.'),
            for (final (index, movement) in movements.indexed)
              _MovementRow(movement: movement, isLast: index == movements.length - 1),
          ],
        ),
      ),
    );
  }
}

class _MovementRow extends StatelessWidget {
  const _MovementRow({required this.movement, required this.isLast});

  final StockMovement movement;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final (bg, fg) = toneColors(context, movement.isOut ? AppTone.success : AppTone.info);
    final arrow = movement.isOut ? Icons.north_east_rounded : Icons.south_west_rounded;
    final muted = TextStyle(color: t.muted, fontSize: 12);
    const strong = TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700);

    Widget pill(String label, double size) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadii.pill)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(arrow, size: size, color: fg),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(color: fg, fontSize: size, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 68,
            child: Column(
              children: [
                FittedBox(fit: BoxFit.scaleDown, child: pill(movement.type, 11)),
                if (!isLast) Expanded(child: Container(width: 2, color: t.border)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 2, bottom: isLast ? 0 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(movement.documentNo, style: strong.copyWith(fontSize: 13)),
                  const SizedBox(height: 2),
                  Text(
                    [
                      if (movement.date case final date?) DateFormat('d MMM yyyy').format(date),
                      if (movement.warehouseCode.isNotEmpty) movement.warehouseCode,
                    ].join(' · '),
                    style: muted,
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 12,
                    runSpacing: 2,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('Nett ', style: muted),
                          Text('\$${movement.nett.toStringAsFixed(2)}', style: strong),
                        ],
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('Cost ', style: muted),
                          CostText('\$${movement.cost.toStringAsFixed(2)}', style: strong),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Align(alignment: Alignment.topRight, child: pill('${movement.quantity}', 13)),
        ],
      ),
    );
  }
}
