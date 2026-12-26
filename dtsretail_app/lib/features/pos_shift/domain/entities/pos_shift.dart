import 'pay_summary.dart';

class PosShift {
  const PosShift({
    required this.companyId,
    required this.branchId,
    required this.terminalId,
    required this.termName,
    required this.shiftNo,
    required this.shiftDateStr,
    required this.logOnDateTimeStr,
    required this.logOffDateTimeStr,
    required this.posOperatorId,
    required this.amountCash,
    required this.amountNonCash,
    required this.amountVariance,
    required this.openAmount,
    required this.cashInDraw,
    required this.cashCollected,
    required this.amountDrawn,
    required this.targetAmount,
    required this.totalGstAmount,
    required this.totalBills,
    required this.totalQty,
    required this.totalCost,
    required this.lineDelYN,
    required this.totalLineDel,
    required this.voidSaleYN,
    required this.totalVoidSale,
    required this.paymentSummary,
    this.standardRatedSales = 0,
    this.zeroRatedSales = 0,
    this.rounding = 0,
    this.vouchersSold = 0,
    this.vouchersRedeemed = 0,
    this.depositsReceived = 0,
    this.depositsRedeemed = 0,
    this.depositsRefunded = 0,
    this.cashWithdrawn = 0,
    this.cashExpenses = 0,
  });

  final String companyId;
  final String branchId;
  final String terminalId;
  final String? termName;
  final String shiftNo;
  final String shiftDateStr;
  final String? logOnDateTimeStr;
  final String? logOffDateTimeStr;
  final String? posOperatorId;
  final double amountCash;
  final double amountNonCash;
  final double amountVariance;
  final double openAmount;
  final double cashInDraw;
  final double cashCollected;
  final double amountDrawn;
  final double targetAmount;
  final double totalGstAmount;
  final int totalBills;
  final double totalQty;
  final double totalCost;
  final bool lineDelYN;
  final int totalLineDel;
  final bool voidSaleYN;
  final int totalVoidSale;
  final List<PaySummary> paymentSummary;
  final double standardRatedSales;
  final double zeroRatedSales;
  final double rounding;
  final double vouchersSold;
  final double vouchersRedeemed;
  final double depositsReceived;
  final double depositsRedeemed;
  final double depositsRefunded;
  final double cashWithdrawn;
  final double cashExpenses;

  /// A null/empty logoff timestamp means the shift is still active.
  bool get isOpen => logOffDateTimeStr == null || logOffDateTimeStr!.isEmpty;

  /// There is no standalone "total sales" field on the backend DTO — this
  /// matches exactly how the real reference app (dtsretail-inv) computes it:
  /// the sum of the payment-method breakdown.
  double get totalSales => paymentSummary.fold(0.0, (sum, p) => sum + p.totalAmount);

  /// Null when the shift has no bills. [totalCost] is cost of goods, not sales,
  /// so it must not be used here.
  double? get averageBill => totalBills == 0 ? null : totalSales / totalBills;

  /// The till's own timestamps are local shop time without an offset.
  DateTime? get startedAt => DateTime.tryParse(logOnDateTimeStr ?? '');
  DateTime? get endedAt => DateTime.tryParse(logOffDateTimeStr ?? '');
}
