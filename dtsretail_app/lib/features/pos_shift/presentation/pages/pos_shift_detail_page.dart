import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../../shared/widgets/app_page_scaffold.dart';
import '../../domain/entities/pos_shift.dart';
import '../providers/pos_shift_providers.dart';
import '../shift_format.dart';
import '../widgets/shift_summary_tab.dart';
import '../widgets/shift_transactions_tab.dart';

class PosShiftDetailPage extends ConsumerStatefulWidget {
  const PosShiftDetailPage({super.key, required this.shift});

  final PosShift shift;

  @override
  ConsumerState<PosShiftDetailPage> createState() => _PosShiftDetailPageState();
}

class _PosShiftDetailPageState extends ConsumerState<PosShiftDetailPage> {
  int _tab = 0;

  /// Where, who and when.
  String _subtitle(PosShift shift) {
    final start = shift.startedAt;
    final end = shift.endedAt;
    return [
      shift.termName ?? shift.terminalId,
      if (shift.posOperatorId?.isNotEmpty ?? false) shift.posOperatorId!,
      if (start != null)
        end == null
            ? 'since ${formatStamp(start.toIso8601String())}'
            : DateUtils.isSameDay(start, end)
            ? '${DateFormat('d MMM').format(start)}, ${formatClock(start)}–${formatClock(end)}'
            : '${formatStamp(start.toIso8601String())} – ${formatStamp(end.toIso8601String())}',
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final shift = widget.shift;
    final billsProvider = shiftBillsProvider((
      companyId: shift.companyId,
      branchId: shift.branchId,
      terminalId: shift.terminalId,
      shiftNo: shift.shiftNo,
    ));
    final bills = ref.watch(billsProvider);
    void reload() => ref.invalidate(billsProvider);
    Future<void> refresh() async {
      reload();
      try {
        await ref.read(billsProvider.future);
      } catch (_) {
        // The tabs show the provider's error state.
      }
    }

    final count = bills.valueOrNull?.length;

    return AppPageScaffold(
      currentPath: '/pos-shifts',
      title: 'Shift #${shift.shiftNo}',
      showBack: true,
      subtitle: _subtitle(shift),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: SegmentedTabs(
              labels: ['Summary', count == null ? 'Transactions' : 'Transactions ($count)'],
              selected: _tab,
              onChanged: (tab) => setState(() => _tab = tab),
            ),
          ),
          Expanded(
            // Both tabs stay alive so a search survives a look at the summary.
            child: IndexedStack(
              index: _tab,
              children: [
                RefreshIndicator(
                  onRefresh: refresh,
                  child: ShiftSummaryTab(shift: shift, bills: bills, onRetry: reload),
                ),
                RefreshIndicator(
                  onRefresh: refresh,
                  child: ShiftTransactionsTab(bills: bills, onRetry: reload),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
