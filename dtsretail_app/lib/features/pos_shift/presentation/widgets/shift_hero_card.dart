import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../domain/entities/pos_shift.dart';
import '../shift_format.dart';
import 'pos_shift_status_chip.dart';

/// How much the shift took, how it did against its target, and its counts.
class ShiftHeroCard extends StatelessWidget {
  const ShiftHeroCard({super.key, required this.shift});

  final PosShift shift;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final average = shift.averageBill;
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Total sales',
                        style: TextStyle(color: t.muted, fontSize: 12, fontWeight: FontWeight.w500),
                      ),
                    ),
                    PosShiftStatusChip(isOpen: shift.isOpen),
                  ],
                ),
                Row(
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          formatMoney(shift.totalSales),
                          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, height: 1.2),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    DrawerVariancePill(shift: shift),
                  ],
                ),
                if (shift.targetAmount > 0) ...[
                  const SizedBox(height: 8),
                  _TargetProgress(sales: shift.totalSales, target: shift.targetAmount),
                ],
              ],
            ),
          ),
          Divider(height: 1, color: t.border),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  _Figure('Receipts', formatQuantity(shift.totalBills)),
                  const VerticalDivider(),
                  _Figure('Items sold', formatQuantity(shift.totalQty)),
                  const VerticalDivider(),
                  _Figure('Avg receipt', average == null ? '–' : formatMoney(average)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: context.tokens.muted, fontSize: 12),
          ),
        ],
      ),
    ),
  );
}

/// The drawer is only counted at close, so an open shift has no variance yet.
class DrawerVariancePill extends StatelessWidget {
  const DrawerVariancePill({super.key, required this.shift});

  final PosShift shift;

  @override
  Widget build(BuildContext context) {
    if (shift.isOpen) return const StatusPill(label: 'Cash not counted');
    final variance = shift.amountVariance;
    if (variance.abs() < .005) return const StatusPill(label: 'Cash balanced', tone: AppTone.success);
    return StatusPill(
      label: 'Cash ${variance < 0 ? 'short' : 'over'} ${formatMoney(variance.abs())}',
      tone: variance < 0 ? AppTone.danger : AppTone.warning,
    );
  }
}

class _TargetProgress extends StatelessWidget {
  const _TargetProgress({required this.sales, required this.target});

  final double sales;
  final double target;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final share = sales / target;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: share.clamp(0, 1).toDouble(),
            minHeight: 6,
            color: t.fill,
            backgroundColor: t.skeleton,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          '${(share * 100).round()}% of ${formatMoney(target)} target',
          style: TextStyle(color: t.muted, fontSize: 12),
        ),
      ],
    );
  }
}
