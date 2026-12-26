import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../shared/widgets/app_page_scaffold.dart';
import '../../../notifications/domain/app_notification.dart';
import '../../domain/entities/pos_shift.dart';
import '../providers/pos_shift_providers.dart';
import 'pos_shift_detail_page.dart';

/// Null when the server does not list the shift.
final _shiftProvider = FutureProvider.autoDispose.family<PosShift?, ShiftReference>((ref, wanted) async {
  final shifts = await ref.watch(searchPosShiftsUsecaseProvider)(
    companyId: wanted.companyId,
    branchId: wanted.branchId,
    terminalId: wanted.terminalId,
    fromDate: wanted.from,
    toDate: wanted.to,
  );
  return shifts.where((shift) => shift.shiftNo == wanted.shiftNo).firstOrNull;
});

/// Shift detail for a shift known only by its number, such as from a
/// notification.
class PosShiftLookupPage extends ConsumerWidget {
  const PosShiftLookupPage({super.key, required this.shift});

  final ShiftReference? shift;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wanted = shift;
    final found = wanted == null ? const AsyncData<PosShift?>(null) : ref.watch(_shiftProvider(wanted));
    if (found.valueOrNull case final shift?) return PosShiftDetailPage(shift: shift);

    void retry() {
      if (wanted != null) ref.invalidate(_shiftProvider(wanted));
    }

    return AppPageScaffold(
      currentPath: '/pos-shifts',
      eyebrow: 'Shift detail',
      title: wanted == null ? 'Shift' : 'Shift #${wanted.shiftNo}',
      showBack: true,
      showWarehouse: false,
      body: found.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => AppErrorView(message: '$error', onRetry: retry),
        data: (_) => AppErrorView(
          title: 'Shift not found',
          message: 'The server does not list this shift yet. Try again in a moment.',
          onRetry: retry,
        ),
      ),
    );
  }
}
