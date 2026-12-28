import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/widgets/added_items.dart';
import '../../../../shared/widgets/grouped_list.dart';
import '../../../pos_shift/presentation/shift_format.dart';
import '../../domain/entities/stock_pick_line.dart';

/// One product of a pick that is being edited.
class StockPickLineCard extends StatelessWidget {
  const StockPickLineCard({
    super.key,
    required this.line,
    required this.place,
    required this.onQtyChanged,
    required this.onRemove,
    this.isLatest = false,
  });

  final StockPickLine line;
  final RowPlace place;
  final ValueChanged<double> onQtyChanged;
  final VoidCallback onRemove;
  final bool isLatest;

  static const _code = (label: 'Code', width: 124.0, end: false);
  static const _price = (label: 'Price', width: 92.0, end: true);
  static const _total = (label: 'Value', width: 104.0, end: true);

  static const heading = AddedItemsHeading(
    qtyLabel: 'Quantity',
    columns: [_code, _price],
    columnsAfterQty: [_total],
  );

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(color: context.tokens.muted, fontSize: 13);
    final price = formatMoney(line.priceWithGst);
    final total = formatMoney(line.total);
    return AddedItemRow(
      id: '${line.productTypeCode}_${line.productCode}',
      title: line.productTitle.isEmpty ? line.productCode : line.productTitle,
      subtitle: line.productCode,
      qty: line.qty,
      onQtyChanged: onQtyChanged,
      onRemove: onRemove,
      place: place,
      isLatest: isLatest,
      detail: Text(
        '$price each · $total',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
      columns: [
        (_code, Text(line.productCode, maxLines: 1, overflow: TextOverflow.ellipsis, style: muted)),
        (_price, Text(price, style: muted)),
      ],
      columnsAfterQty: [
        (_total, Text(total, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700))),
      ],
    );
  }
}
