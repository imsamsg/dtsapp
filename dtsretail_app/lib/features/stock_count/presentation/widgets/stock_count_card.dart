import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/widgets/record_card.dart';
import '../../domain/entities/stock_count.dart';
import 'stock_count_status_chip.dart';

class StockCountCard extends StatelessWidget {
  const StockCountCard({super.key, required this.stockCount, required this.onTap});

  final StockCount stockCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final variance = stockCount.totalVarQty;
    final varianceColor = variance > 0
        ? t.primary
        : (variance < 0 ? t.warningFg : t.muted);

    return RecordCard(
      id: stockCount.stockcntId,
      status: StockCountStatusChip(status: stockCount.status),
      headline: '${stockCount.whseCode} · ${stockCount.totalItems} items',
      footer: stockCount.stockcntDate,
      trailing: variance.toStringAsFixed(1),
      trailingColor: varianceColor,
      onTap: onTap,
    );
  }
}
