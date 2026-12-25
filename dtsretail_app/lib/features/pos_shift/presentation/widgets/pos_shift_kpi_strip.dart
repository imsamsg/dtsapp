import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/widgets/app_components.dart';

class PosShiftKpiStrip extends StatelessWidget {
  const PosShiftKpiStrip({
    super.key,
    required this.totalSales,
    required this.cash,
    required this.nonCash,
    required this.variance,
  });

  final double totalSales;
  final double cash;
  final double nonCash;
  final double variance;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final varianceColor = variance == 0 ? t.muted : t.dangerFg;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      child: Row(
        children: [
          Expanded(child: _KpiCell(label: 'Total Sales', value: totalSales.toStringAsFixed(2))),
          Expanded(child: _KpiCell(label: 'Cash', value: cash.toStringAsFixed(2))),
          Expanded(child: _KpiCell(label: 'Non-Cash', value: nonCash.toStringAsFixed(2))),
          Expanded(child: _KpiCell(label: 'Variance', value: variance.toStringAsFixed(2), valueColor: varianceColor)),
        ],
      ),
    );
  }
}

class _KpiCell extends StatelessWidget {
  const _KpiCell({required this.label, required this.value, this.valueColor});

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: valueColor)),
        const SizedBox(height: 4),
        Text(label, style: TextStyle(fontSize: 11, color: context.tokens.muted)),
      ],
    );
  }
}
