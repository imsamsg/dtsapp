import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/widgets/added_items.dart';
import '../../../../shared/widgets/grouped_list.dart';
import '../../../pos_shift/presentation/shift_format.dart';
import '../../../product/presentation/widgets/product_thumb.dart';
import '../../domain/entities/stock_pick_line.dart';

/// One product of a pick that is being edited: picture, title and code, the
/// quantity, then a full-width row with the price and the value.
class StockPickLineCard extends StatelessWidget {
  const StockPickLineCard({
    super.key,
    required this.line,
    required this.companyId,
    required this.place,
    required this.onQtyChanged,
    required this.onRemove,
    this.isLatest = false,
  });

  final StockPickLine line;
  final String companyId;
  final RowPlace place;
  final ValueChanged<double> onQtyChanged;
  final VoidCallback onRemove;
  final bool isLatest;

  static const _code = (label: 'Code', width: 124.0, end: false);
  static const _price = (label: 'Price', width: 92.0, end: true);
  static const _total = (label: 'Value', width: 104.0, end: true);

  static const heading = AddedItemsHeading(qtyLabel: 'Quantity', columns: [_code, _price], columnsAfterQty: [_total]);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final muted = TextStyle(color: t.muted, fontSize: 13);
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
      leading: ProductThumb(
        companyId: companyId,
        productTypeCode: line.productTypeCode,
        productCode: line.productCode,
        imageUrl: line.imageUrl,
        heroPrefix: 'pick-line',
      ),
      detail: Row(
        children: [
          IconValue(icon: Icons.sell_outlined, label: 'Price', text: '$price each'),
          const Spacer(),
          IconValue(icon: Icons.payments_outlined, label: 'Value', text: total, strong: true),
        ],
      ),
      columns: [
        (_code, Text(line.productCode, maxLines: 1, overflow: TextOverflow.ellipsis, style: muted)),
        (_price, Text(price, style: muted)),
      ],
      columnsAfterQty: [(_total, Text(total, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)))],
    );
  }
}
