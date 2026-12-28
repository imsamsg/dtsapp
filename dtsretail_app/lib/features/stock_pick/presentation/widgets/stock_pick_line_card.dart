import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/widgets/added_items.dart';
import '../../../../shared/widgets/grouped_list.dart';
import '../../../pos_shift/presentation/shift_format.dart';
import '../../../product/presentation/providers/product_providers.dart';
import '../../../product/presentation/widgets/product_image.dart';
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
      leading: _LineCover(line: line, companyId: companyId),
      detail: Row(
        children: [
          _IconText(icon: Icons.sell_outlined, label: 'Price', text: '$price each'),
          const Spacer(),
          _IconText(icon: Icons.payments_outlined, label: 'Value', text: total, strong: true),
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

class _IconText extends StatelessWidget {
  const _IconText({required this.icon, required this.label, required this.text, this.strong = false});

  final IconData icon;
  final String label;
  final String text;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      label: '$label $text',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: strong ? t.primary : t.muted),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontSize: strong ? 13.5 : 12.5,
              fontWeight: strong ? FontWeight.w700 : FontWeight.w600,
              color: strong ? t.text : t.muted,
            ),
          ),
        ],
      ),
    );
  }
}

/// The product's picture. Items loaded from the server look it up.
class _LineCover extends ConsumerWidget {
  const _LineCover({required this.line, required this.companyId});

  final StockPickLine line;
  final String companyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url =
        line.imageUrl ??
        ref
            .watch(
              productDetailProvider((
                companyId: companyId,
                productTypeCode: line.productTypeCode,
                productCode: line.productCode,
              )),
            )
            .valueOrNull
            ?.imageUrl;
    return SizedBox(
      width: 36,
      height: 48,
      child: ProductImage(
        imageUrl: url,
        heroTag: 'pick-line-${line.productTypeCode}-${line.productCode}',
        borderRadius: 5,
        fallbackIconSize: 18,
      ),
    );
  }
}
