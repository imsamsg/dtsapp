/// One receipt of a POS shift with its lines and payments.
class ShiftBill {
  const ShiftBill({
    required this.transId,
    required this.soldAt,
    required this.cashier,
    required this.subTotal,
    required this.discount,
    required this.gst,
    required this.rounding,
    required this.total,
    required this.totalQty,
    required this.lines,
    required this.payments,
  });

  final String transId;
  final DateTime? soldAt;
  final String? cashier;
  final double subTotal;
  final double discount;
  final double gst;
  final double rounding;
  final double total;
  final double totalQty;
  final List<ShiftBillLine> lines;
  final List<ShiftBillPayment> payments;

  double get change => payments.fold(0.0, (sum, p) => sum + p.change);

  /// [query] is compared ignoring case; an empty query matches every receipt.
  bool matches(String query) => matchesReceipt(query) || lines.any((line) => line.matches(query));

  bool matchesReceipt(String query) => transId.toLowerCase().contains(query.trim().toLowerCase());
}

class ShiftBillLine {
  const ShiftBillLine({
    required this.productCode,
    required this.barcode,
    required this.title,
    required this.quantity,
    required this.unitPrice,
    required this.discount,
    required this.amount,
    this.isRefunded = false,
  });

  final String productCode;
  final String barcode;
  final String title;
  final int quantity;
  final double unitPrice;
  final double discount;
  final double amount;
  final bool isRefunded;

  bool matches(String query) {
    final q = query.trim().toLowerCase();
    return [productCode, barcode, title].any((field) => field.toLowerCase().contains(q));
  }
}

class ShiftBillPayment {
  const ShiftBillPayment({required this.mode, required this.tendered, required this.change});

  final String mode;
  final double tendered;
  final double change;
}
