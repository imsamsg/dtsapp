import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/widgets/record_card.dart';
import '../../domain/entities/pos_shift.dart';
import 'pos_shift_status_chip.dart';

class PosShiftCard extends StatelessWidget {
  const PosShiftCard({super.key, required this.shift, required this.onTap});

  final PosShift shift;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final variance = shift.amountVariance;

    return RecordCard(
      id: '${shift.termName ?? shift.terminalId} · #${shift.shiftNo}',
      status: PosShiftStatusChip(isOpen: shift.isOpen),
      headline: shift.totalSales.toStringAsFixed(2),
      headlineSize: 24,
      footer: shift.shiftDateStr,
      trailing: variance.toStringAsFixed(2),
      trailingColor: variance == 0 ? t.muted : t.dangerFg,
      onTap: onTap,
    );
  }
}
