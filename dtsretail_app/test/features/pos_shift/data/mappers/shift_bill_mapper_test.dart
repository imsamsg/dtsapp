import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/features/pos_shift/data/mappers/shift_bill_mapper.dart';

void main() {
  test('maps a bill with its lines and payments', () {
    final bill = shiftBillFromJson({
      'transId': 'A2607200002',
      'transDate': '2026-07-20T00:00:00',
      'transTime': '14:05:09',
      'createdBy': 'OP01',
      'subTotal': 54.0,
      'discAmt': 4.0,
      'taxAmt': 4.13,
      'roundAmt': null,
      'totalAmt': 50,
      'totalQty': 1.0,
      'details': [
        {
          'productCode': '2007786553',
          'prodBarcode': '9789889900113',
          'prodTitle': 'The Long Road Home',
          'productDesc': 'LONG ROAD',
          'quantity': 1,
          'unitPrice': 54.0,
          'discAmount': 4.0,
          'nettAmount': 50.0,
          'itemRefundYN': false,
        },
        {'productCode': 'X1', 'prodBarcode': null, 'prodTitle': null, 'productDesc': 'Gift wrap', 'quantity': null},
      ],
      'payments': [
        {'paymentMode': 'CASH', 'amountLc': 60.0, 'amountFc': 60.0, 'amountChange': 10.0},
      ],
    });

    expect(bill.soldAt, DateTime(2026, 7, 20, 14, 5, 9));
    expect(bill.total, 50);
    expect(bill.rounding, 0);
    expect(bill.lines.first.title, 'The Long Road Home');
    expect(bill.lines.last.title, 'Gift wrap');
    expect(bill.lines.last.barcode, '');
    expect(bill.change, 10);
  });

  test('tolerates a bill with no time, lines or payments', () {
    final bill = shiftBillFromJson({'transId': 'A1', 'transDate': null, 'transTime': null, 'details': null});
    expect(bill.soldAt, isNull);
    expect(bill.lines, isEmpty);
    expect(bill.payments, isEmpty);
  });
}
