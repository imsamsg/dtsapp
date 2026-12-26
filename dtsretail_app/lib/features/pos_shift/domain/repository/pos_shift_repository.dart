import '../entities/pos_shift.dart';
import '../entities/shift_bill.dart';

abstract interface class PosShiftRepository {
  Future<List<PosShift>> search({
    required String companyId,
    required String branchId,
    String? terminalId,
    DateTime? fromDate,
    DateTime? toDate,
  });

  Future<List<ShiftBill>> getBills({
    required String companyId,
    required String branchId,
    required String terminalId,
    required String shiftNo,
  });
}
