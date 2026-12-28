import 'package:flutter/material.dart';
import '../../../app/theme/app_theme.dart';
import '../../pos_shift/presentation/shift_format.dart';
import '../domain/receive_models.dart';

/// Why [line] cannot be added to this receipt, or null when it can.
String? orderLineBlock(PoLine line, {required String currCode, required bool isAdded}) {
  if (isAdded) return 'Already added';
  if (line.lockedBy case final receipt?) return 'Order is held by receipt $receipt';
  if (!line.isIn(currCode)) return 'Ordered in ${line.currCode}, invoice is in $currCode';
  return null;
}

/// One open order line to choose, with what tells it apart from the others.
class OrderLineTile extends StatelessWidget {
  const OrderLineTile({
    super.key,
    required this.line,
    required this.currCode,
    required this.blockedReason,
    required this.onTap,
    this.selected,
    this.showProduct = true,
    this.showOrder = true,
  });

  final PoLine line;
  final String currCode;
  final String? blockedReason;
  final VoidCallback onTap;

  /// Shows a tick box when set.
  final bool? selected;

  /// Off when every line shown is the same product.
  final bool showProduct;

  /// Off when the order is named above the lines.
  final bool showOrder;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final blocked = blockedReason != null;
    final nett = unitNettOf(line.unitPrice, line.discInd, line.discVal);
    final order = [line.docNo, if (line.docDate case final date?) formatDay(date)].join(' · ');
    return InkWell(
      onTap: blocked ? null : onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            if (selected case final selected?) ...[
              if (blocked)
                Icon(Icons.lock_outline_rounded, size: 20, color: t.muted, semanticLabel: 'Not available')
              else
                Icon(
                  selected ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                  color: selected ? t.primary : t.muted,
                  semanticLabel: selected ? 'Selected' : 'Not selected',
                ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    showProduct ? line.description : order,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w700, color: blocked ? t.muted : t.text),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    blockedReason ?? (showProduct
                            ? [line.prodCode, if (showOrder) line.docNo].join(' · ')
                            : 'Line ${line.lineNo}'),
                    style: TextStyle(color: blocked ? t.warningFg : t.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('${formatQuantity(line.outstandingQty)} due', style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(
                  '${line.currCode.isEmpty ? currCode : line.currCode} ${formatAmount(nett)}',
                  style: TextStyle(color: t.muted, fontSize: 12),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
