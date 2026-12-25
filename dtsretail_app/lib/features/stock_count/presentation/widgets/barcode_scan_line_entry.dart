import 'package:flutter/material.dart';
import '../../../../shared/widgets/line_entry_card.dart';
import '../../domain/entities/stock_count_line.dart';
import 'variance_badge.dart';

class BarcodeScanLineEntry extends StatelessWidget {
  const BarcodeScanLineEntry({
    super.key,
    required this.lines,
    required this.onScanPressed,
    required this.onSearchPressed,
    required this.onQtyChanged,
    required this.onRemove,
    this.isVisible,
  });

  final List<StockCountLine> lines;
  final VoidCallback onScanPressed;
  final VoidCallback onSearchPressed;
  final void Function(int index, double qty) onQtyChanged;
  final void Function(int index) onRemove;
  final bool Function(StockCountLine line)? isVisible;

  @override
  Widget build(BuildContext context) {
    return LineEntryList(
      qtyLabel: 'Counted quantity',
      onScanPressed: onScanPressed,
      onSearchPressed: onSearchPressed,
      onQtyChanged: onQtyChanged,
      onRemove: onRemove,
      isVisible: isVisible == null ? null : (i) => isVisible!(lines[i]),
      detailBuilder: (i) => VarianceBadge(line: lines[i]),
      lines: [
        for (final line in lines)
          (
            key: '${line.productTypeCode}_${line.productCode}',
            title: line.productTitle.isEmpty ? line.productCode : line.productTitle,
            code: line.productCode,
            qty: line.countQty,
          ),
      ],
    );
  }
}
