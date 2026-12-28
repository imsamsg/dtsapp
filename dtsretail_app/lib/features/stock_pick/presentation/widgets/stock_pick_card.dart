import 'package:flutter/material.dart';
import '../../../../shared/widgets/grouped_list.dart';
import '../../../../shared/widgets/record_row.dart';
import '../../../pos_shift/presentation/shift_format.dart';
import '../../domain/entities/stock_pick.dart';
import 'stock_pick_status_chip.dart';

class StockPickCard extends StatelessWidget {
  const StockPickCard({super.key, required this.stockPick, required this.place, required this.onTap});

  final StockPick stockPick;
  final RowPlace place;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final items = stockPick.totalItems;
    return RecordRow(
      title: stockPick.stockPickId,
      subtitle:
          '${stockPick.whseCode} · ${formatStamp(stockPick.stockPickDate)} · $items ${items == 1 ? 'item' : 'items'}',
      value: 'Qty ${formatQuantity(stockPick.totalQty)}',
      status: StockPickStatusChip(status: stockPick.status),
      place: place,
      onTap: onTap,
    );
  }
}
