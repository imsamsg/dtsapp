import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/features/pos_shift/domain/entities/shift_bill.dart';
import 'package:dtsretail_app/features/pos_shift/domain/entities/shift_sales_insights.dart';

ShiftBill _bill(DateTime at, double total, {List<ShiftBillLine> lines = const []}) => ShiftBill(
  transId: at.toString(),
  soldAt: at,
  cashier: null,
  subTotal: total,
  discount: 1,
  gst: 0,
  rounding: 0,
  total: total,
  totalQty: 1,
  lines: lines,
  payments: const [],
);

ShiftBillLine _line(String code, int quantity, {bool refunded = false}) => ShiftBillLine(
  productCode: code,
  barcode: '',
  title: code,
  quantity: quantity,
  unitPrice: 10,
  discount: 0,
  amount: quantity * 10,
  isRefunded: refunded,
);

void main() {
  test('groups by hour across midnight and keeps quiet hours', () {
    final insights = ShiftSalesInsights.fromBills([
      _bill(DateTime(2026, 7, 21, 0, 10), 5),
      _bill(DateTime(2026, 7, 20, 22, 50), 20),
      _bill(DateTime(2026, 7, 20, 22, 5), 10),
    ]);
    expect(insights.hourly.map((h) => h.amount), [30, 0, 5]);
    expect(insights.busiestHour!.hour, DateTime(2026, 7, 20, 22));
    expect(insights.busiestHour!.bills, 2);
    expect(insights.discounts, 3);
  });

  test('skips the hourly view when sales span more than a day', () {
    final insights = ShiftSalesInsights.fromBills([
      _bill(DateTime(2026, 7, 20, 9), 5),
      _bill(DateTime(2026, 7, 22, 9), 5),
    ]);
    expect(insights.hourly, isEmpty);
  });

  test('ranks products by quantity across receipts, leaving out refunds', () {
    final insights = ShiftSalesInsights.fromBills([
      _bill(DateTime(2026, 7, 20, 9), 5, lines: [_line('A', 2), _line('B', 3), _line('C', 9, refunded: true)]),
      _bill(DateTime(2026, 7, 20, 10), 5, lines: [_line('A', 2)]),
    ]);
    expect(insights.topProducts.map((p) => (p.productCode, p.quantity)), [('A', 4), ('B', 3)]);
  });
}
