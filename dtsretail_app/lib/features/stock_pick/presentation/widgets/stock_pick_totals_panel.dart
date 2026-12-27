import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../pos_shift/presentation/shift_format.dart';
import '../../domain/entities/stock_pick_line.dart';

/// Warehouse and running totals above the items of a pick.
class StockPickTotalsPanel extends StatelessWidget {
  const StockPickTotalsPanel({super.key, required this.warehouse, required this.lines});

  final String warehouse;
  final List<StockPickLine> lines;

  @override
  Widget build(BuildContext context) {
    final qty = lines.fold<double>(0, (sum, line) => sum + line.qty);
    final price = lines.fold<double>(0, (sum, line) => sum + line.total);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: BoxDecoration(
        gradient: AppColors.brandGradient,
        borderRadius: BorderRadius.circular(AppRadii.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.warehouse_outlined, size: 14, color: Colors.white),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  warehouse,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          IntrinsicHeight(
            child: Row(
              children: [
                _Total(key: const Key('total_items'), label: 'Total items', value: '${lines.length}'),
                const _Line(),
                _Total(key: const Key('total_qty'), label: 'Total qty', value: formatQuantity(qty)),
                const _Line(),
                _Total(key: const Key('total_price'), label: 'Total price', value: formatMoney(price), flex: 3),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line();

  @override
  Widget build(BuildContext context) => Container(
    width: 1,
    margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
    color: Colors.white.withValues(alpha: .3),
  );
}

class _Total extends StatelessWidget {
  const _Total({super.key, required this.label, required this.value, this.flex = 2});

  final String label;
  final String value;
  final int flex;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: flex,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Large amounts shrink instead of being cut off.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: const TextStyle(color: Colors.white, fontSize: 21, height: 1.2, fontWeight: FontWeight.w700),
            ),
          ),
          Text(label, maxLines: 1, style: const TextStyle(color: Colors.white, fontSize: 11)),
        ],
      ),
    );
  }
}
