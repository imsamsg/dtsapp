import 'package:flutter/material.dart';
import '../../../../shared/widgets/grouped_list.dart';
import '../../../../shared/widgets/record_row.dart';
import '../../domain/entities/pos_shift.dart';
import '../shift_format.dart';
import 'pos_shift_status_chip.dart';
import 'shift_hero_card.dart';

/// One shift in the list. A closed one says whether its cash was right.
class PosShiftCard extends StatelessWidget {
  const PosShiftCard({super.key, required this.shift, required this.place, required this.onTap});

  final PosShift shift;
  final RowPlace place;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final time = shift.isOpen ? shift.startedAt : shift.endedAt;
    return RecordRow(
      title: '${shift.termName ?? shift.terminalId} · #${shift.shiftNo}',
      subtitle: '${shift.isOpen ? 'Opened' : 'Closed'}${time == null ? '' : ' ${_when(time)}'}',
      value: formatMoney(shift.totalSales),
      status: shift.isOpen ? const PosShiftStatusChip(isOpen: true) : DrawerVariancePill(shift: shift),
      place: place,
      onTap: onTap,
    );
  }

  /// The clock alone, unless it is not on the day the shift is listed under.
  String _when(DateTime time) {
    final day = DateTime.tryParse(shift.shiftDateStr);
    final sameDay = day != null && day.year == time.year && day.month == time.month && day.day == time.day;
    return sameDay ? formatClock(time) : formatStamp(time.toIso8601String());
  }
}
