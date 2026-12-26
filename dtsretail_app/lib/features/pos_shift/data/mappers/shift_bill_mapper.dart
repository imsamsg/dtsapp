import '../../domain/entities/shift_bill.dart';

/// Maps one bill of `GET /pos/shiftbills`.
ShiftBill shiftBillFromJson(Map<String, dynamic> json) {
  return ShiftBill(
    transId: _text(json['transId']),
    soldAt: _soldAt(json['transDate'], json['transTime']),
    cashier: json['createdBy'] as String?,
    subTotal: _number(json['subTotal']),
    discount: _number(json['discAmt']),
    gst: _number(json['taxAmt']),
    rounding: _number(json['roundAmt']),
    total: _number(json['totalAmt']),
    totalQty: _number(json['totalQty']),
    lines: [for (final line in _list(json['details'])) _line(line)],
    payments: [for (final payment in _list(json['payments'])) _payment(payment)],
  );
}

ShiftBillLine _line(Map<String, dynamic> json) {
  final title = _text(json['prodTitle']);
  return ShiftBillLine(
    productCode: _text(json['productCode']),
    barcode: _text(json['prodBarcode']),
    title: title.isEmpty ? _text(json['productDesc']) : title,
    quantity: _number(json['quantity']).round(),
    unitPrice: _number(json['unitPrice']),
    discount: _number(json['discAmount']),
    amount: _number(json['nettAmount']),
    isRefunded: json['itemRefundYN'] == true,
  );
}

ShiftBillPayment _payment(Map<String, dynamic> json) {
  return ShiftBillPayment(
    mode: _text(json['paymentMode']),
    tendered: _number(json['amountLc'] ?? json['amountFc']),
    change: _number(json['amountChange']),
  );
}

/// `transDate` carries only the day (its time is always midnight); the time of
/// sale is in `transTime`.
DateTime? _soldAt(Object? date, Object? time) {
  final day = _text(date).split('T').first;
  if (day.isEmpty) return null;
  final clock = _text(time);
  return DateTime.tryParse(clock.isEmpty ? day : '${day}T$clock');
}

String _text(Object? value) => value?.toString().trim() ?? '';

double _number(Object? value) => (value as num?)?.toDouble() ?? 0;

Iterable<Map<String, dynamic>> _list(Object? value) => (value as List? ?? const []).cast<Map<String, dynamic>>();
