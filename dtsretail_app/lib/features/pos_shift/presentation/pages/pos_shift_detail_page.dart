import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../../shared/widgets/app_page_scaffold.dart';
import '../../domain/entities/pos_shift.dart';
import '../providers/pos_shift_providers.dart';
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
      eyebrow: 'Shift detail',
      title: 'Shift #${shift.shiftNo}',
      showBack: true,
      // A shift belongs to one terminal, so switching warehouse has no effect here.
      showWarehouse: false,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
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
