import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../domain/entities/stock_pick.dart';
import 'stock_pick_status_chip.dart';

class StockPickCard extends StatelessWidget {
  const StockPickCard({super.key, required this.stockPick, required this.onTap});

  final StockPick stockPick;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 8, offset: const Offset(0, 2))],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(stockPick.stockPickId, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                      const SizedBox(width: 8),
                      StockPickStatusChip(status: stockPick.status),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${stockPick.whseCode} · ${stockPick.totalItems} items',
                    style: const TextStyle(color: AppColors.neutral, fontSize: 12),
                  ),
                ],
              ),
            ),
            Text(
              stockPick.totalQty.toStringAsFixed(1),
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }
}
