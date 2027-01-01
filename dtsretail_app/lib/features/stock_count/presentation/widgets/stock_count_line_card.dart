import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/widgets/added_items.dart';
import '../../../../shared/widgets/grouped_list.dart';
import '../../domain/entities/stock_count_line.dart';
import 'variance_badge.dart';

/// One product of a count that is being edited.
class StockCountLineCard extends StatelessWidget {
  const StockCountLineCard({
    super.key,
    required this.line,
    required this.place,
    required this.onQtyChanged,
    required this.onRemove,
    this.isLatest = false,
  });

  final StockCountLine line;
  final RowPlace place;
  final ValueChanged<double> onQtyChanged;
  final VoidCallback onRemove;
  final bool isLatest;

  static const _code = (label: 'Code', width: 124.0, end: false);
  static const _system = (label: 'System', width: 76.0, end: true);
  static const _difference = (label: 'Difference', width: 104.0, end: true);

  static const heading = AddedItemsHeading(
    qtyLabel: 'Counted',
    columns: [_code, _system],
    columnsAfterQty: [_difference],
  );

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(color: context.tokens.muted, fontSize: 13);
    final system = line.compQty;
    return AddedItemRow(
      id: '${line.productTypeCode}_${line.productCode}',
      title: line.productTitle.isEmpty ? line.productCode : line.productTitle,
      subtitle: line.shelves.isEmpty ? line.productCode : '${line.productCode} · ${line.shelfSummary}',
      qty: line.countQty,
      onQtyChanged: onQtyChanged,
      onRemove: onRemove,
      place: place,
      isLatest: isLatest,
      detail: VarianceBadge(line: line),
      options: [
        if (system != null && system >= 0 && system != line.countQty)
          (
            icon: Icons.playlist_add_check_rounded,
            label: 'Set to the system quantity, ${formatQty(system)}',
            onTap: () => onQtyChanged(system),
          ),
      ],
      columns: [
        (_code, Text(line.productCode, maxLines: 1, overflow: TextOverflow.ellipsis, style: muted)),
        (_system, Text(system == null ? '–' : formatQty(system), style: muted)),
      ],
      columnsAfterQty: [(_difference, VarianceLabel(line: line))],
    );
  }
}
