import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../domain/entities/shift_bill.dart';
import '../shift_format.dart';
import 'shift_parts.dart';

/// A receipt (parent) that opens to its product lines and payment (children).
class ShiftBillCard extends StatelessWidget {
  const ShiftBillCard({super.key, required this.bill, required this.expanded, required this.onToggle, this.query = ''});

  final ShiftBill bill;
  final bool expanded;
  final VoidCallback onToggle;

  /// Lines matching a non-empty query are highlighted.
  final String query;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final modes = {for (final p in bill.payments) p.mode}.join(' + ');
    final details = [
      if (bill.soldAt != null) formatClock(bill.soldAt!),
      '${formatQuantity(bill.totalQty)} ${bill.totalQty == 1 ? 'item' : 'items'}',
      if (modes.isNotEmpty) modes,
    ].join(' · ');
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: expanded,
            child: InkWell(
              onTap: onToggle,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 11, 10, 11),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            bill.transId,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            details,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: t.muted, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      formatMoney(bill.total),
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, fontFeatures: tabularFigures),
                    ),
                    const SizedBox(width: 4),
                    AnimatedRotation(
                      turns: expanded ? .5 : 0,
                      duration: const Duration(milliseconds: 180),
                      child: Icon(Icons.keyboard_arrow_down_rounded, size: 22, color: t.muted),
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            alignment: Alignment.topCenter,
            child: expanded ? _BillDetail(bill: bill, query: query.trim()) : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

class _BillDetail extends StatelessWidget {
  const _BillDetail({required this.bill, required this.query});

  final ShiftBill bill;
  final String query;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.bg,
        border: Border(top: BorderSide(color: t.border)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              // The rail ties the lines to the receipt above them.
              decoration: BoxDecoration(
                border: Border(left: BorderSide(color: t.skeleton, width: 2)),
              ),
              padding: const EdgeInsets.only(left: 6),
              child: Column(
                children: [
                  if (bill.lines.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(6),
                      child: Text('No product lines on this receipt.', style: TextStyle(color: t.muted, fontSize: 13)),
                    ),
                  for (final line in bill.lines)
                    _BillLine(line: line, highlighted: query.isNotEmpty && line.matches(query)),
                ],
              ),
            ),
            Padding(
              // Matches the inset of the lines, so every amount shares one edge.
              padding: const EdgeInsets.only(right: 6),
              child: _BillTotals(bill: bill),
            ),
          ],
        ),
      ),
    );
  }
}

class _BillTotals extends StatelessWidget {
  const _BillTotals({required this.bill});

  final ShiftBill bill;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const ShiftRule(),
        AmountRow('Subtotal', formatMoney(bill.subTotal)),
        if (bill.discount != 0) AmountRow('Discount', formatMoney(-bill.discount.abs())),
        if (bill.gst != 0) AmountRow('GST', formatMoney(bill.gst)),
        if (bill.rounding != 0) AmountRow('Rounding', formatMoney(bill.rounding)),
        AmountRow('Total', formatMoney(bill.total), emphasized: true),
        if (bill.payments.isNotEmpty) const ShiftRule(),
        for (final p in bill.payments) AmountRow('Paid by ${p.mode}', formatMoney(p.tendered)),
        if (bill.change != 0) AmountRow('Change given', formatMoney(bill.change)),
        if (bill.cashier?.isNotEmpty ?? false) AmountRow('Cashier', bill.cashier!),
      ],
    );
  }
}

class _BillLine extends StatelessWidget {
  const _BillLine({required this.line, required this.highlighted});

  final ShiftBillLine line;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final caption = TextStyle(color: t.muted, fontSize: 12);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 1),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        color: highlighted ? t.tint : null,
        borderRadius: BorderRadius.circular(AppRadii.small),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  line.title.isEmpty ? line.productCode : line.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, height: 1.3),
                ),
                const SizedBox(height: 2),
                Text([line.productCode, line.barcode].where((s) => s.isNotEmpty).join(' · '), style: caption),
                Text(
                  [
                    '${line.quantity} × ${formatMoney(line.unitPrice)}',
                    if (line.discount != 0) '${formatMoney(line.discount.abs())} off',
                  ].join(' · '),
                  style: caption,
                ),
                if (line.isRefunded)
                  const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: StatusPill(label: 'Refunded', tone: AppTone.warning),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            formatMoney(line.amount),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              height: 1.3,
              fontFeatures: tabularFigures,
            ),
          ),
        ],
      ),
    );
  }
}
