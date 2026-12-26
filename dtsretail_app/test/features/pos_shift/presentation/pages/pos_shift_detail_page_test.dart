import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/features/pos_shift/domain/entities/pay_summary.dart';
import 'package:dtsretail_app/core/api/api_exception.dart';
import 'package:dtsretail_app/core/services/barcode_scanner_service.dart';
import 'package:dtsretail_app/features/pos_shift/domain/entities/pos_shift.dart';
import 'package:dtsretail_app/features/pos_shift/domain/entities/shift_bill.dart';
import 'package:dtsretail_app/features/pos_shift/presentation/pages/pos_shift_detail_page.dart';
import 'package:dtsretail_app/features/pos_shift/presentation/providers/pos_shift_providers.dart';

/// Grow the test surface so all content in the ListView is rendered.
/// ListView only lays out children within the viewport (plus a small cache extent),
/// so items past that are never built and find() doesn't see them.
Future<void> _growSurface(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(400, 2200));
  addTearDown(() => tester.binding.setSurfaceSize(null));
}

PosShift _shift({
  bool lineDelYN = false,
  bool voidSaleYN = false,
  List<PaySummary> paymentSummary = const [],
  int totalBills = 20,
  double totalCost = 300,
  String? logOff = '2026-07-20T17:46:00',
  double variance = -2.5,
}) {
  return PosShift(
    companyId: 'BAS',
    branchId: 'BAS1',
    terminalId: 'T01',
    termName: 'Main Counter',
    shiftNo: '202507003',
    shiftDateStr: '2026-07-20',
    logOnDateTimeStr: '2026-07-20T08:00:00',
    logOffDateTimeStr: logOff,
    posOperatorId: 'OP01',
    amountCash: 500,
    amountNonCash: 250,
    amountVariance: variance,
    openAmount: 100,
    cashInDraw: 600,
    cashCollected: 500,
    amountDrawn: 597.5,
    targetAmount: 500,
    totalGstAmount: 42,
    totalBills: totalBills,
    totalQty: 55,
    totalCost: totalCost,
    lineDelYN: lineDelYN,
    totalLineDel: 2,
    voidSaleYN: voidSaleYN,
    totalVoidSale: 3,
    paymentSummary: paymentSummary,
  );
}


final _bills = [
  ShiftBill(
    transId: 'A2607200002',
    soldAt: DateTime(2026, 7, 20, 14, 5),
    cashier: 'OP01',
    subTotal: 54,
    discount: 4,
    gst: 4.13,
    rounding: 0,
    total: 50,
    totalQty: 1,
    lines: const [
      ShiftBillLine(
        productCode: '2007786553',
        barcode: '9789889900113',
        title: 'The Long Road Home',
        quantity: 1,
        unitPrice: 54,
        discount: 4,
        amount: 50,
      ),
    ],
    payments: const [ShiftBillPayment(mode: 'CASH', tendered: 60, change: 10)],
  ),
  ShiftBill(
    transId: 'A2607200001',
    soldAt: DateTime(2026, 7, 20, 9, 30),
    cashier: 'OP01',
    subTotal: 24,
    discount: 0,
    gst: 1.98,
    rounding: 0,
    total: 24,
    totalQty: 2,
    lines: const [
      ShiftBillLine(
        productCode: '3001',
        barcode: '4006381333931',
        title: 'Fineliner Pen',
        quantity: 2,
        unitPrice: 12,
        discount: 0,
        amount: 24,
      ),
    ],
    payments: const [ShiftBillPayment(mode: 'NETS', tendered: 24, change: 0)],
  ),
];

class _FakeScanner extends BarcodeScannerService {
  const _FakeScanner(this.code);
  final String code;

  @override
  Future<String?> scan(BuildContext context) async => code;
}

Future<void> _pump(
  WidgetTester tester, {
  PosShift? shift,
  Future<List<ShiftBill>> Function()? load,
  String scanned = '',
}) async {
  await _growSurface(tester);
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        shiftBillsProvider.overrideWith((ref, key) => load == null ? _bills : load()),
        barcodeScannerServiceProvider.overrideWithValue(_FakeScanner(scanned)),
      ],
      child: MaterialApp(home: PosShiftDetailPage(shift: shift ?? _shift())),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openTransactions(WidgetTester tester) async {
  await tester.tap(find.textContaining('Transactions'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('summary shows start, end, duration and every section', (tester) async {
    await _pump(tester);

    expect(find.text('Main Counter'), findsOneWidget);
    expect(find.text('CLOSED'), findsOneWidget);
    expect(find.text('8:00 AM'), findsOneWidget);
    expect(find.text('5:46 PM'), findsOneWidget);
    expect(find.text('Mon, 20 Jul 2026'), findsNWidgets(2));
    expect(find.text('9h 46m'), findsOneWidget);
    for (final title in ['Payments', 'Sales by hour', 'Top products', 'Cash drawer', 'Sales and tax']) {
      expect(find.text(title), findsOneWidget, reason: title);
    }
    expect(find.text(r'$2.50 short'), findsOneWidget);
    expect(find.text(r'Busiest 2 PM · $50.00'), findsOneWidget);
  });

  testWidgets('an open shift shows no end time and no variance', (tester) async {
    await _pump(tester, shift: _shift(logOff: null, variance: 0));

    expect(find.text('OPEN'), findsOneWidget);
    expect(find.text('In progress'), findsOneWidget);
    expect(find.text('Drawer not counted'), findsOneWidget);
    expect(find.text('Drawer balanced'), findsNothing);
  });

  testWidgets('payment rows come from the data and share one right edge', (tester) async {
    await _pump(
      tester,
      shift: _shift(
        paymentSummary: const [
          PaySummary(payMode: 'STARDUST_CREDIT', totalAmount: 1120),
          PaySummary(payMode: 'MOONBEAM_WALLET', totalAmount: 30.5),
        ],
      ),
    );

    expect(find.text('STARDUST_CREDIT'), findsOneWidget);
    expect(find.text('MOONBEAM_WALLET'), findsOneWidget);
    final edges = {
      for (final amount in [r'$1,120.00', r'$30.50', r'$250.00']) tester.getTopRight(find.text(amount)).dx,
    };
    expect(edges, hasLength(1));
  });

  testWidgets('average receipt is sales, not cost, over receipts', (tester) async {
    await _pump(
      tester,
      shift: _shift(totalCost: 300, paymentSummary: const [PaySummary(payMode: 'CASH', totalAmount: 750)]),
    );
    expect(find.text(r'$37.50'), findsOneWidget);
    expect(find.text(r'$15.00'), findsNothing);

    await _pump(tester, shift: _shift(totalBills: 0, variance: 0));
    expect(find.text('–'), findsOneWidget);
  });

  testWidgets('shows line deletions and void sales only when flagged', (tester) async {
    await _pump(tester);
    expect(find.text('Line deletions'), findsNothing);
    expect(find.text('Void sales'), findsNothing);

    await _pump(tester, shift: _shift(lineDelYN: true, voidSaleYN: true));
    expect(find.text('Line deletions'), findsOneWidget);
    expect(find.text('Void sales'), findsOneWidget);
  });

  testWidgets('a receipt opens to its lines and payment, and closes again', (tester) async {
    await _pump(tester);
    await _openTransactions(tester);

    expect(find.text('Transactions (2)'), findsOneWidget);
    expect(find.text('2 receipts'), findsOneWidget);
    expect(find.text('Paid by CASH'), findsNothing);

    await tester.tap(find.text('A2607200002'));
    await tester.pumpAndSettle();
    expect(find.text('2007786553 · 9789889900113'), findsOneWidget);
    expect(find.text('Paid by CASH'), findsOneWidget);
    expect(find.text('Change given'), findsOneWidget);

    await tester.tap(find.text('A2607200002'));
    await tester.pumpAndSettle();
    expect(find.text('Paid by CASH'), findsNothing);
  });

  for (final (field, query, opens) in [
    ('receipt', 'a2607200001', false),
    ('product code', '3001', true),
    ('barcode', '4006381333931', true),
    ('title', 'fineliner', true),
  ]) {
    testWidgets('searches by $field', (tester) async {
      await _pump(tester);
      await _openTransactions(tester);
      await tester.enterText(find.byKey(const Key('shift_transaction_search')), query);
      await tester.pumpAndSettle();

      expect(find.text('1 of 2 receipts'), findsOneWidget);
      expect(find.text('A2607200001'), findsOneWidget);
      expect(find.text('A2607200002'), findsNothing);
      // A product hit opens the receipt; a receipt hit leaves it closed.
      expect(find.text('Paid by NETS'), opens ? findsOneWidget : findsNothing);
    });
  }

  testWidgets('scanning a barcode searches for it, and clearing restores the list', (tester) async {
    await _pump(tester, scanned: '4006381333931');
    await _openTransactions(tester);
    await tester.tap(find.byTooltip('Scan barcode').first);
    await tester.pumpAndSettle();
    expect(find.text('1 of 2 receipts'), findsOneWidget);

    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    expect(find.text('2 receipts'), findsOneWidget);
  });

  testWidgets('no match says so', (tester) async {
    await _pump(tester);
    await _openTransactions(tester);
    await tester.enterText(find.byKey(const Key('shift_transaction_search')), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('No matching receipts'), findsOneWidget);
  });

  testWidgets('when receipts fail to load the summary still shows, and retry recovers', (tester) async {
    var calls = 0;
    await _pump(tester, load: () async {
      if (calls++ == 0) throw const ServerException('Server error. Please try again later.');
      return _bills;
    });
    expect(find.text('Cash drawer'), findsOneWidget);
    expect(find.text('Sales by hour'), findsNothing);

    await _openTransactions(tester);
    expect(find.text("Couldn't load transactions"), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Retry'));
    await tester.pumpAndSettle();
    expect(find.text('2 receipts'), findsOneWidget);
  });
}
