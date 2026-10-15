// lib/features/stock_pick/presentation/widgets/stock_pick_line_entry.dart
import 'package:flutter/material.dart';
import '../../../../shared/widgets/line_entry_card.dart';
import '../../domain/entities/stock_pick_line.dart';

class StockPickLineEntry extends StatelessWidget {
  const StockPickLineEntry({
    super.key,
    required this.lines,
    required this.onScanPressed,
    required this.onSearchPressed,
    required this.onQtyChanged,
    required this.onRemove,
  });

  final List<StockPickLine> lines;
  final VoidCallback onScanPressed;
  final VoidCallback onSearchPressed;
  final void Function(int index, double qty) onQtyChanged;
  final void Function(int index) onRemove;

  @override
  Widget build(BuildContext context) {
    return LineEntryList(
      qtyLabel: 'Pick quantity',
      onScanPressed: onScanPressed,
      onSearchPressed: onSearchPressed,
      onQtyChanged: onQtyChanged,
      onRemove: onRemove,
      lines: [
        for (final line in lines)
          (
            key: '${line.productTypeCode}_${line.productCode}',
            title: line.productTitle.isEmpty ? line.productCode : line.productTitle,
            code: line.productCode,
            qty: line.qty,
          ),
      ],
    );
  }
}
