import 'package:flutter/material.dart';
import '../../../../shared/widgets/added_items.dart';
import '../../../pos_shift/presentation/shift_format.dart';
import '../../domain/entities/stock_pick_line.dart';

class StockPickLineCard extends StatelessWidget {
  StockPickLineCard({
    required this.line,
    required this.onQtyChanged,
    required this.onRemove,
    this.isLatest = false,
  }) : super(key: ValueKey('${line.productTypeCode}_${line.productCode}'));

  final StockPickLine line;
  final ValueChanged<double> onQtyChanged;
  final VoidCallback onRemove;
  final bool isLatest;

  @override
  Widget build(BuildContext context) {
    return AddedItemCard(
      id: '${line.productTypeCode}_${line.productCode}',
      title: line.productTitle.isEmpty ? line.productCode : line.productTitle,
      subtitle: '${formatMoney(line.priceWithGst)} · ${line.productCode}',
      qty: line.qty,
      onQtyChanged: onQtyChanged,
      onRemove: onRemove,
      isLatest: isLatest,
    );
  }
}
