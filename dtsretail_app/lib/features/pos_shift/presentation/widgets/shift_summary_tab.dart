import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../../shared/widgets/panel_columns.dart';
import '../../domain/entities/pos_shift.dart';
import '../../domain/entities/shift_bill.dart';
import '../../domain/entities/shift_sales_insights.dart';
import '../shift_format.dart';
import 'hourly_sales_chart.dart';
import 'shift_hero_card.dart';
import 'shift_parts.dart';

class ShiftSummaryTab extends StatelessWidget {
  const ShiftSummaryTab({super.key, required this.shift, required this.bills, required this.onRetry});

  final PosShift shift;
  final AsyncValue<List<ShiftBill>> bills;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final loaded = bills.valueOrNull;
    final insights = loaded == null ? null : ShiftSalesInsights.fromBills(loaded);
    final hero = ShiftHeroCard(shift: shift);
    final figures = _KeyFigures(shift: shift);
    final payments = _Payments(shift: shift);
    final activity = [
      if (insights != null) ...[
        if (insights.hourly.length > 1) _SalesByHour(insights: insights),
        if (insights.topProducts.isNotEmpty) _TopProducts(products: insights.topProducts),
      ] else
        _InsightsPending(error: bills.isLoading ? null : bills.error, onRetry: onRetry),
    ];
    final drawer = _CashDrawer(shift: shift);
    final breakdown = _SalesBreakdown(shift: shift, discounts: insights?.discounts ?? 0);
    final exceptions = [if (shift.lineDelYN || shift.voidSaleYN) _Exceptions(shift: shift)];
    return ListView(
      key: const PageStorageKey('shift_summary'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      children: [
        PanelColumns(
          gap: 10,
          left: [hero, figures, payments, ...exceptions],
          right: [...activity, drawer, breakdown],
          single: [hero, figures, payments, ...activity, drawer, breakdown, ...exceptions],
        ),
      ],
    );
  }
}

class _KeyFigures extends StatelessWidget {
  const _KeyFigures({required this.shift});

  final PosShift shift;

  @override
  Widget build(BuildContext context) {
    final average = shift.averageBill;
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: IntrinsicHeight(
        child: Row(
          children: [
            _figure(context, 'Receipts', formatQuantity(shift.totalBills)),
            const VerticalDivider(),
            _figure(context, 'Items sold', formatQuantity(shift.totalQty)),
            const VerticalDivider(),
            _figure(context, 'Avg receipt', average == null ? '–' : formatMoney(average)),
          ],
        ),
      ),
    );
  }

  Widget _figure(BuildContext context, String label, String value) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: context.tokens.muted, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

class _Payments extends StatelessWidget {
  const _Payments({required this.shift});

  final PosShift shift;

  @override
  Widget build(BuildContext context) {
    final modes = [...shift.paymentSummary]..sort((a, b) => b.totalAmount.compareTo(a.totalAmount));
    final total = shift.totalSales;
    return ShiftSection(
      icon: Icons.payments_outlined,
      title: 'Payments',
      children: [
        if (modes.isEmpty) Text('No payments recorded yet.', style: TextStyle(color: context.tokens.muted, fontSize: 13)),
        for (final mode in modes)
          _PaymentRow(label: mode.payMode, amount: mode.totalAmount, share: total <= 0 ? 0 : mode.totalAmount / total),
        const ShiftRule(),
        AmountRow('Cash', formatMoney(shift.amountCash)),
        AmountRow('Non-cash', formatMoney(shift.amountNonCash)),
        AmountRow('Total', formatMoney(total), emphasized: true),
      ],
    );
  }
}

/// Mode, share bar, percentage and amount in fixed columns.
class _PaymentRow extends StatelessWidget {
  const _PaymentRow({required this.label, required this.amount, required this.share});

  final String label;
  final double amount;
  final double share;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: share.clamp(0, 1).toDouble(),
                minHeight: 6,
                color: t.fill,
                backgroundColor: t.skeleton,
              ),
            ),
          ),
          SizedBox(
            width: 42,
            child: Text(
              '${(share * 100).round()}%',
              textAlign: TextAlign.right,
              style: TextStyle(color: t.muted, fontSize: 12, fontFeatures: tabularFigures),
            ),
          ),
          SizedBox(
            width: 92,
            child: Text(
              formatMoney(amount),
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, fontFeatures: tabularFigures),
            ),
          ),
        ],
      ),
    );
  }
}

class _SalesByHour extends StatelessWidget {
  const _SalesByHour({required this.insights});

  final ShiftSalesInsights insights;

  @override
  Widget build(BuildContext context) {
    final busiest = insights.busiestHour!;
    return ShiftSection(
      icon: Icons.schedule_rounded,
      title: 'Sales by hour',
      trailing: Text(
        'Busiest ${DateFormat('h a').format(busiest.hour)} · ${formatMoney(busiest.amount)}',
        style: TextStyle(color: context.tokens.muted, fontSize: 12),
      ),
      children: [const SizedBox(height: 4), HourlySalesChart(hours: insights.hourly)],
    );
  }
}

class _TopProducts extends StatelessWidget {
  const _TopProducts({required this.products});

  final List<ProductSales> products;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return ShiftSection(
      icon: Icons.star_outline_rounded,
      title: 'Top products',
      children: [
        for (final (i, p) in products.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                SizedBox(
                  width: 20,
                  child: Text('${i + 1}', style: TextStyle(color: t.muted, fontSize: 12, fontWeight: FontWeight.w600)),
                ),
                Expanded(
                  child: Text(
                    p.title.isEmpty ? p.productCode : p.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                ),
                SizedBox(
                  width: 48,
                  child: Text(
                    '× ${p.quantity}',
                    textAlign: TextAlign.right,
                    style: TextStyle(color: t.muted, fontSize: 12, fontFeatures: tabularFigures),
                  ),
                ),
                SizedBox(
                  width: 86,
                  child: Text(
                    formatMoney(p.amount),
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, fontFeatures: tabularFigures),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Stands in for the sections that need the shift's receipts.
class _InsightsPending extends StatelessWidget {
  const _InsightsPending({required this.error, required this.onRetry});

  final Object? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final failure = error;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: failure == null
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(child: SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5))),
            )
          : Row(
              children: [
                Expanded(
                  child: Text(
                    failure is ApiException ? failure.message : 'Unable to load hourly sales and top products.',
                    style: TextStyle(color: context.tokens.muted, fontSize: 13),
                  ),
                ),
                TextButton(onPressed: onRetry, child: const Text('Retry')),
              ],
            ),
    );
  }
}

class _CashDrawer extends StatelessWidget {
  const _CashDrawer({required this.shift});

  final PosShift shift;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final variance = shift.amountVariance;
    return ShiftSection(
      icon: Icons.point_of_sale_rounded,
      title: 'Cash drawer',
      children: [
        AmountRow('Opening float', formatMoney(shift.openAmount)),
        AmountRow('Cash collected', formatMoney(shift.cashCollected)),
        if (shift.cashWithdrawn != 0) AmountRow('Cash withdrawn', formatMoney(shift.cashWithdrawn)),
        if (shift.cashExpenses != 0) AmountRow('Cash expenses', formatMoney(shift.cashExpenses)),
        if (shift.amountDrawn != 0) AmountRow('Amount drawn', formatMoney(shift.amountDrawn)),
        const ShiftRule(),
        AmountRow('Counted in drawer', shift.isOpen ? 'At close' : formatMoney(shift.cashInDraw)),
        AmountRow(
          'Variance',
          shift.isOpen ? '–' : formatMoney(variance),
          emphasized: true,
          valueColor: shift.isOpen
              ? t.muted
              : variance.abs() < .005
              ? t.successFg
              : variance < 0
              ? t.dangerFg
              : t.warningFg,
        ),
      ],
    );
  }
}

class _SalesBreakdown extends StatelessWidget {
  const _SalesBreakdown({required this.shift, required this.discounts});

  final PosShift shift;
  final double discounts;

  @override
  Widget build(BuildContext context) {
    final optional = [
      ('Standard-rated sales', shift.standardRatedSales),
      ('Zero-rated sales', shift.zeroRatedSales),
      ('Discounts given', discounts),
      ('Rounding', shift.rounding),
      ('Gift vouchers sold', shift.vouchersSold),
      ('Gift vouchers redeemed', shift.vouchersRedeemed),
      ('Deposits received', shift.depositsReceived),
      ('Deposits redeemed', shift.depositsRedeemed),
      ('Deposits refunded', shift.depositsRefunded),
    ];
    return ShiftSection(
      icon: Icons.receipt_long_outlined,
      title: 'Sales and tax',
      children: [
        AmountRow('GST', formatMoney(shift.totalGstAmount)),
        for (final (label, amount) in optional)
          if (amount != 0) AmountRow(label, formatMoney(amount)),
      ],
    );
  }
}

class _Exceptions extends StatelessWidget {
  const _Exceptions({required this.shift});

  final PosShift shift;

  @override
  Widget build(BuildContext context) {
    return ShiftSection(
      icon: Icons.flag_outlined,
      title: 'To review',
      children: [
        if (shift.lineDelYN) AmountRow('Line deletions', shift.totalLineDel.toString()),
        if (shift.voidSaleYN) AmountRow('Void sales', shift.totalVoidSale.toString()),
      ],
    );
  }
}
