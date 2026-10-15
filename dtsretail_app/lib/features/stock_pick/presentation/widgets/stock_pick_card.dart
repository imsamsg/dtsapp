import 'package:flutter/material.dart';
import '../../../../shared/widgets/record_card.dart';
import '../../domain/entities/stock_pick.dart';
import 'stock_pick_status_chip.dart';

class StockPickCard extends StatelessWidget {
  const StockPickCard({super.key, required this.stockPick, required this.onTap});

  final StockPick stockPick;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return RecordCard(
      id: stockPick.stockPickId,
      status: StockPickStatusChip(status: stockPick.status),
      headline: '${stockPick.whseCode} · ${stockPick.totalItems} items',
      footer: stockPick.stockPickDate,
      trailing: stockPick.totalQty.toStringAsFixed(1),
      onTap: onTap,
    );
  }
}
