import 'package:flutter/material.dart';
import '../../../../shared/widgets/added_items.dart';
import '../../domain/entities/stock_count_line.dart';
import 'variance_badge.dart';

class StockCountLineCard extends StatelessWidget {
  StockCountLineCard({
    required this.line,
    required this.onQtyChanged,
    required this.onRemove,
    this.isLatest = false,
  }) : super(key: ValueKey('${line.productTypeCode}_${line.productCode}'));

  final StockCountLine line;
  final ValueChanged<double> onQtyChanged;
  final VoidCallback onRemove;
  final bool isLatest;

  @override
  Widget build(BuildContext context) {
    return AddedItemCard(
      id: '${line.productTypeCode}_${line.productCode}',
      title: line.productTitle.isEmpty ? line.productCode : line.productTitle,
      subtitle: line.productCode,
      qty: line.countQty,
      onQtyChanged: onQtyChanged,
      onRemove: onRemove,
      isLatest: isLatest,
      detail: VarianceBadge(line: line, compact: true),
    );
  }
}
