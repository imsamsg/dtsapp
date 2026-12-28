import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/widgets/grouped_list.dart';
import '../../../../shared/widgets/record_row.dart';
import '../../../pos_shift/presentation/shift_format.dart';
import '../../domain/entities/stock_count.dart';
import 'stock_count_status_chip.dart';
import 'variance_badge.dart';

class StockCountCard extends StatelessWidget {
  const StockCountCard({super.key, required this.stockCount, required this.place, required this.onTap});

  final StockCount stockCount;
  final RowPlace place;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final items = stockCount.totalItems;
    final net = stockCount.totalVarQty;
    return RecordRow(
      title: stockCount.stockcntId,
      subtitle:
          '${stockCount.whseCode} · ${formatStamp(stockCount.stockcntDate)} · $items ${items == 1 ? 'item' : 'items'}',
      note: net == 0
          ? null
          : Text(
              'Net difference ${formatSignedQty(net)}',
              style: TextStyle(
                color: net < 0 ? context.tokens.dangerFg : context.tokens.warningFg,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
      value: '${formatQty(stockCount.totalCountQty)} counted',
      status: StockCountStatusChip(status: stockCount.status),
      place: place,
      onTap: onTap,
    );
  }
}
