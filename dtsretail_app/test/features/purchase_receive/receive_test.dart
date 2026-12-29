import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:dtsretail_app/core/widgets/scanned_items_panel.dart';
import 'package:dtsretail_app/core/services/barcode_scanner_service.dart';
import 'package:dtsretail_app/features/authentication/domain/entities/auth_session.dart';
import 'package:dtsretail_app/features/authentication/presentation/providers/auth_providers.dart';
import 'package:dtsretail_app/features/product/domain/entities/product.dart';
import 'package:dtsretail_app/features/product/domain/repository/product_repository.dart';
import 'package:dtsretail_app/features/product/presentation/providers/product_providers.dart';
import 'package:dtsretail_app/features/purchase_receive/data/receive_repository.dart';
import 'package:dtsretail_app/features/purchase_receive/domain/receive_models.dart';
import 'package:dtsretail_app/features/purchase_receive/data/book_lookup.dart';
import 'package:dtsretail_app/features/purchase_receive/domain/scanned_invoice.dart';
import 'package:dtsretail_app/features/purchase_receive/presentation/new_product_page.dart';
import 'package:dtsretail_app/features/purchase_receive/presentation/receive_page.dart';
import 'package:dtsretail_app/features/purchase_receive/presentation/scan_import_page.dart';
import 'package:dtsretail_app/features/product/presentation/providers/product_insights_providers.dart';
import 'package:dtsretail_app/shared/warehouse/current_warehouse.dart';
import 'package:dtsretail_app/shared/warehouse/warehouse_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

PoLine _line(
  String po,
  int no, {
  String code = 'P1',
  double due = 5,
  double price = 10,
  String disc = '%',
  double discVal = 0,
  String curr = 'USD',
  String? lockedBy,
}) => PoLine.fromJson({
  'docNo': po, 'subDocNo': '00', 'lineNo': no, 'prodTypeCode': 'BOOK', 'prodCode': code, 'prodDesc': 'Item $code',
  'barcode': 'B$code', 'outstandingQty': due, 'unitPrice': price, 'discInd': disc, 'discVal': discVal,
  'currCode': curr, 'lockedBy': lockedBy,
});

SupplierInvoice _invoice({double subTotal = 100, double gst = 9, List<InvoiceCharge> charges = const []}) =>
    SupplierInvoice(
      number: 'INV1', date: DateTime(2026, 12, 20), warehouse: 'W01', currCode: 'USD', exchRate: 1.35, gstRate: 9,
      subTotal: subTotal, gst: gst, charges: charges,
    );

class _FakeRepo implements ReceiveRepository {
  _FakeRepo(this.lines);

  final List<PoLine> lines;
  final actions = <String>[];
  Map<String, dynamic>? payload;
  bool refuseStock = false;
  SupplierItemPrice? price;

  @override
  Future<SupplierTerms> supplierTerms(String companyId, String suppCode) async => (
    name: 'Acme Books', localCurrency: 'SGD', currencies: ['USD', 'SGD'], gstCode: 'SR', gstRate: 9.0,
    gstRates: [0.0, 9.0], shipMode: 'SEA', creditTerm: '30',
  );

  @override
  Future<double?> exchangeRate(String companyId, String currCode) async => 1.35;

  @override
  Future<List<ChargeCode>> chargeCodes(String companyId) async => [(code: 'FRT', description: 'Freight')];

  @override
  Future<List<OpenOrder>> openOrders(String companyId, String branchId, String suppCode) async => [
    for (final po in {for (final l in lines) l.docNo})
      (docNo: po, date: null, lines: 1, currCode: 'USD', subTotal: 50, reference: ''),
  ];

  @override
  Future<List<PoLine>> orderLines(String companyId, String branchId, String suppCode, String docNo) async {
    actions.add('open $docNo');
    return [for (final l in lines) if (l.docNo == docNo) l];
  }

  @override
  Future<List<PoLine>> findLines(String companyId, String branchId, String suppCode, String text) async {
    actions.add('find $text');
    return [for (final l in lines) if (l.barcode.contains(text)) l];
  }

  @override
  Future<SupplierItemPrice?> supplierPrice(String companyId, String suppCode, String type, String code) async => price;

  Map<String, dynamic>? product;

  @override
  Future<String> nextProductCode(String companyId) async => 'B2612001';

  @override
  Future<void> createProduct(Map<String, dynamic> product, String userId) async {
    this.product = product;
    actions.add('product ${product['productCode']}');
  }

  @override
  Future<String> create(Map<String, dynamic> payload, String userId) async {
    this.payload = payload;
    actions.add('create');
    return 'PM1';
  }

  @override
  Future<void> approve(String companyId, String branchId, String id, String userId) async => actions.add('approve $id');

  @override
  Future<void> updateStock(String companyId, String branchId, String id, String userId) async {
    if (refuseStock) {
      refuseStock = false;
      throw StateError('down');
    }
    actions.add('stock $id');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Products implements ProductRepository {
  @override
  Future<ProductSearchResult> search({
    required String companyId, String? searchString, int searchKey = 0, int page = 0, int size = 20,
    String sortBy = '', String sortDirection = '',
  }) async => ProductSearchResult(
    items: [
      if (searchString == 'BNEW')
        const Product(
          companyId: 'BAS', productTypeCode: 'BOOK', productCode: 'NEW', productBarcode: 'BNEW',
          productTitle: 'Unordered book', productBrand: '', isEnabled: true, isDiscontinued: false,
          priceWithGst: 0, priceWithoutGst: 0, cost: 0, uom: 'EA', qtyOnHand: 0,
        ),
    ],
    totalPages: 1, totalElements: 1,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Scanner implements BarcodeScannerService {
  String next = 'BP1';

  @override
  Future<String?> scan(BuildContext context) async => next;

  @override
  Future<void> scanMany(
    BuildContext context, {
    required String title,
    required Future<ScanOutcome> Function(String code) onCode,
  }) async => onCode(next);
}

class _Auth extends StateNotifier<AuthState> implements AuthStateNotifier {
  _Auth()
    : super(AuthAuthenticated(AuthSession(
        loginId: 'SAM', firstName: 'Sam', lastName: 'Tan', fullName: 'Sam Tan', companyId: 'BAS', branchId: 'BAS1',
        roleName: 'STAFF', features: const [], accessToken: 'a', refreshToken: 'r',
        accessTokenExpiresAt: DateTime(2100),
      )));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Books implements BookLookup {
  @override
  Future<List<String>> order(String companyId) async => ['GOOGLE', 'ISBNDB'];

  @override
  Future<BookLookupResult> lookup(String companyId, String query) async =>
      (book: null, asked: const ['GOOGLE', 'ISBNDB'], failed: const <String>[]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Map<String, dynamic> _product(String code) =>
    {'productTypeCode': 'BOOK', 'productCode': code, 'productTitle': 'Item $code', 'productBarcode': 'B$code'};

Map<String, dynamic> _scanLine(String code, {double qty = 1, double? unit = 10, double? amount, List<String> products = const []}) => {
  'description': 'Line $code', 'code': code, 'quantity': qty, 'unitPrice': unit, 'amount': amount ?? qty * (unit ?? 0),
  'confidence': 99, 'products': [for (final p in products) _product(p)],
};

ScannedInvoice _scan(List<Map<String, dynamic>> lines, {double? subtotal}) => ScannedInvoice.fromJson({
  'vendorName': 'ACME BOOKS PTE LTD', 'supplier': {'suppCode': 'S1', 'suppName': 'Acme Books', 'score': 1.0},
  'supplierChoices': const [], 'invoiceNo': 'INV9', 'invoiceDate': '20/12/2026', 'subtotal': subtotal, 'tax': null,
  'lines': lines,
});

Future<_Scanner> _open(WidgetTester tester, _FakeRepo repo, {ScannedInvoice? scan}) async {
  tester.view.physicalSize = const Size(420, 1500);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final scanner = _Scanner();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authStateProvider.overrideWith((ref) => _Auth()),
        receiveRepositoryProvider.overrideWithValue(repo),
        productRepositoryProvider.overrideWithValue(_Products()),
        barcodeScannerServiceProvider.overrideWithValue(scanner),
        currentWarehouseProvider.overrideWith((ref) => 'W01'),
        warehousesProvider('BAS').overrideWith((ref) async => const []),
        bookLookupProvider.overrideWithValue(_Books()),
        gstRateProvider('BAS').overrideWith((ref) async => 9.0),
      ],
      child: MaterialApp(home: ReceivePage(suppCode: 'S1', scan: scan)),
    ),
  );
  await tester.pumpAndSettle();
  return scanner;
}

Future<void> _enterInvoice(WidgetTester tester, {required String subTotal}) async {
  await tester.enterText(find.byKey(const Key('invoice_no')), 'INV1');
  await tester.enterText(find.byKey(const Key('sub_total')), subTotal);
  await tester.pump();
  await tester.tap(find.text('Next: add items'));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

String _gst(WidgetTester tester) =>
    tester.widget<TextField>(find.byKey(const Key('gst_amount'))).controller!.text;

bool _canComplete(WidgetTester tester) =>
    tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Complete receipt')).onPressed != null;

void main() {
  _scanTests();
  test('GST may differ from the calculated amount by a few cents only', () {
    expect(SupplierInvoice.autoGst(33.33, 9), 3.0);
    expect(SupplierInvoice.isGstAllowed(9.05, 100, 9), isTrue);
    expect(SupplierInvoice.isGstAllowed(8.95, 100, 9), isTrue);
    expect(SupplierInvoice.isGstAllowed(9.06, 100, 9), isFalse);
    expect(SupplierInvoice.isGstAllowed(8.94, 100, 9), isFalse);
  });

  test('items are matched in the invoice currency, rounding each line as the server does', () {
    final lines = [
      ReceiveLine.fromOrder(_line('PO1', 1, price: 0.335), 3),
      ReceiveLine.fromOrder(_line('PO1', 2, code: 'P2', discVal: 10), 2),
      ReceiveLine.fromOrder(_line('PO1', 3, code: 'P3'), 0),
    ];
    expect(itemsTotal(lines), 19.01); // round2(1.005) + 18.00
    final invoice = _invoice(
      subTotal: 19.01,
      gst: 1.72,
      charges: const [InvoiceCharge(code: 'FRT', description: 'Freight', amount: 10)],
    );
    expect(matchDifference(invoice, lines), 0);
    expect(invoice.total, 30.73);

    final payload = buildReceivePayload(
      companyId: 'BAS', branchId: 'BAS1', suppCode: 'S1', gstCode: 'SR', shipMode: null, creditTerm: null,
      today: DateTime(2026, 12, 25), invoice: invoice, lines: lines,
    );
    expect(payload['docAmountFC'], 19.01);
    expect(payload['docAmountLC'], 25.66);
    expect(payload['gstAmount'], 1.72);
    expect(payload['totalChargesAmtLC'], 13.5);
    expect(payload['charges'], [{'chargesCode': 'FRT', 'amountFC': 10.0, 'amountLC': 13.5}]);
    expect(payload['suppDocDate'], '2026-12-20');
    expect(payload['details'] as List, hasLength(2));
    expect((payload['details'] as List).last, containsPair('poLineNO', 2));
  });

  testWidgets('the invoice step calculates GST and refuses one that is far off', (tester) async {
    await _open(tester, _FakeRepo([]));
    await tester.enterText(find.byKey(const Key('invoice_no')), 'INV1');
    await tester.enterText(find.byKey(const Key('sub_total')), '100');
    await tester.pump();
    expect(_gst(tester), '9.00');

    await tester.enterText(find.byKey(const Key('gst_amount')), '9.50');
    await tester.pump();
    expect(find.text('Must be within 0.05 of 9.00'), findsOneWidget);
    await _tap(tester, 'Next: add items');
    expect(find.text('Scan'), findsNothing);

    await tester.enterText(find.byKey(const Key('gst_amount')), '9.03');
    await _tap(tester, 'Add charge');
    await tester.tap(find.byKey(const Key('charge_code')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('FRT · Freight').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('charge_amount')), '20');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Add charge'));
    await tester.pumpAndSettle();
    expect(find.text('USD 129.03'), findsOneWidget);

    await _tap(tester, 'Next: add items');
    expect(find.text('Scan'), findsOneWidget);
  });

  testWidgets('nothing is loaded until a scan, and the user picks the order when there are several', (tester) async {
    final repo = _FakeRepo([_line('PO1', 1, due: 1), _line('PO2', 1, due: 5), _line('PO3', 1, code: 'P11')]);
    await _open(tester, repo);
    await _enterInvoice(tester, subTotal: '20');
    expect(repo.actions, isEmpty);
    expect(find.text('Item P1'), findsNothing);
    expect(_canComplete(tester), isFalse);

    await _tap(tester, 'Scan');
    expect(find.text('Which order is this for?'), findsOneWidget);
    // BP11 contains BP1 but is another product.
    expect(find.text('PO3'), findsNothing);
    await _tap(tester, 'PO2');
    expect(find.text('USD 10.00 still to add'), findsOneWidget);
    expect(_canComplete(tester), isFalse);

    // The same item again goes on the same order without asking.
    await _tap(tester, 'Scan');
    expect(find.text('Items match the invoice subtotal'), findsOneWidget);
    expect(repo.actions, ['find BP1']);
    expect(_canComplete(tester), isTrue);

    await tester.tap(find.byTooltip('Increase quantity'));
    await tester.pumpAndSettle();
    expect(find.text('USD 10.00 more than the invoice'), findsOneWidget);
    expect(_canComplete(tester), isFalse);
  });

  testWidgets('an order in another currency or held elsewhere cannot be used', (tester) async {
    final repo = _FakeRepo([_line('PO1', 1, curr: 'EUR')]);
    final scanner = await _open(tester, repo);
    await _enterInvoice(tester, subTotal: '20');
    await _tap(tester, 'Scan');
    expect(find.text('BP1 cannot be added. Ordered in EUR, invoice is in USD.'), findsOneWidget);

    repo.lines.add(_line('PO2', 1, code: 'P2', lockedBy: 'PM9'));
    scanner.next = 'BP2';
    await _tap(tester, 'Scan');
    expect(find.text('BP2 cannot be added. Order is held by receipt PM9.'), findsOneWidget);
  });

  testWidgets('items chosen from an order are received, and a failed stock update resumes', (tester) async {
    final repo = _FakeRepo([_line('PO1', 1), _line('PO1', 2, code: 'P2', due: 2)])..refuseStock = true;
    await _open(tester, repo);
    await _enterInvoice(tester, subTotal: '70');
    await _tap(tester, 'Purchase orders');
    expect(repo.actions, isEmpty);
    await _tap(tester, 'PO1');
    await _tap(tester, 'Select all 2');
    await _tap(tester, 'Add 2 items');
    expect(find.text('Items match the invoice subtotal'), findsOneWidget);

    await _tap(tester, 'Complete receipt');
    await _tap(tester, 'Complete and add stock');
    expect(find.textContaining('PM1 is saved but stock was not updated'), findsOneWidget);
    await _tap(tester, 'Retry');
    expect(repo.actions, ['open PO1', 'create', 'approve PM1', 'stock PM1']);
    expect(repo.payload, containsPair('docAmountFC', 70.0));
    expect(repo.payload, containsPair('crTerm', '30'));
  });

  testWidgets('an item over its order blocks completing even when the amounts match', (tester) async {
    await _open(tester, _FakeRepo([_line('PO1', 1, due: 1)]));
    await _enterInvoice(tester, subTotal: '20');
    await _tap(tester, 'Scan');
    await tester.tap(find.byTooltip('Increase quantity'));
    await tester.pumpAndSettle();
    expect(find.text('Only 1 due on this order'), findsOneWidget);
    expect(_canComplete(tester), isFalse);
  });

  testWidgets('an unordered item needs a supplier link, and its price can follow the invoice', (tester) async {
    final repo = _FakeRepo([]);
    final scanner = await _open(tester, repo);
    scanner.next = 'BNEW';
    await _enterInvoice(tester, subTotal: '7.5');
    await _tap(tester, 'Scan');
    expect(find.textContaining('not linked to this supplier'), findsOneWidget);

    repo.price = (currCode: 'USD', price: 8.0, discInd: '%', discVal: 0.0);
    await _tap(tester, 'Scan');
    await _tap(tester, 'Add without an order');
    expect(find.text('USD 0.50 more than the invoice'), findsOneWidget);
    await _tap(tester, '8.00 each');
    await tester.enterText(find.byKey(const Key('unit_price')), '7.5');
    await tester.pump();
    await _tap(tester, 'Use this price');
    expect(_canComplete(tester), isTrue);
    // The totals strip turns green once the items match the invoice.
    expect(find.byKey(const Key('totals_matched')), findsOneWidget);
  });

  testWidgets('back goes to the invoice and keeps the items', (tester) async {
    await _open(tester, _FakeRepo([_line('PO1', 1)]));
    await _enterInvoice(tester, subTotal: '20');
    await _tap(tester, 'Scan');
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Remove the items to change the currency'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('sub_total')), '10');
    await _tap(tester, 'Save and go to items');
    expect(_canComplete(tester), isTrue);
  });

  test('supplier terms and rates are read from the server answers', () async {
    final asked = <Uri>[];
    final dio = Dio(BaseOptions(baseUrl: 'http://x'))
      ..httpClientAdapter = _Answers((uri) {
        asked.add(uri);
        return switch (uri.path) {
          '/suppliers/BAS/S1' => {'suppName': 'Acme', 'currCode': 'USD', 'currencies': ['USD', 'EUR'], 'gstCode': 'SR'},
          '/reference-codes/companygst' => [{'code': 'sr', 'desc': 'Std', 'value': 9}, {'code': 'ZR', 'value': 0}],
          '/fx-rates/rate' => {'data': {'localCurrency': 'SGD', 'rate': 1, 'matchType': 'NONE'}},
          _ => {'lines': [], 'poOptions': [{'docNo': 'PO1', 'docDate': '2026-12-01', 'lines': 2, 'currCode': 'USD', 'subTotal': 5}]},
        };
      });
    final repo = ReceiveRepository(dio);
    final terms = await repo.supplierTerms('BAS', 'S1');
    expect(terms.currencies, ['USD', 'EUR', 'SGD']);
    expect(terms.gstRate, 9);
    expect(terms.gstRates, [0, 9]);
    // No rate set up: the user has to type it, rather than cost stock at 1.
    expect(await repo.exchangeRate('BAS', 'USD'), isNull);
    expect((await repo.openOrders('BAS', 'B1', 'S1')).single.date, DateTime(2026, 12));
    expect(asked.last.queryParameters['size'], '1');
  });
}

class _Answers implements HttpClientAdapter {
  _Answers(this.answer);

  final Object Function(Uri) answer;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? body, Future<void>? cancel) async =>
      ResponseBody.fromString(jsonEncode(answer(options.uri)), 200, headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      });

  @override
  void close({bool force = false}) {}
}

void _scanTests() {
  group('scanned invoice', () {
    test('a line is ready to import only with one exact product, a quantity and a price', () {
      final one = _scan([
        _scanLine('BP1', products: ['P1']),
        _scanLine('X', products: ['P1', 'P2']),
        _scanLine('Y'),
        _scanLine('BP2', unit: null, amount: 0, products: ['P2']),
      ]).lines;
      expect([for (final l in one) scanLineState(l, added: false)],
          [ScanLineState.matched, ScanLineState.choose, ScanLineState.notFound, ScanLineState.incomplete]);
      expect(canImportAll([ScanLineState.matched, ScanLineState.added]), isTrue);
      expect(canImportAll([ScanLineState.matched, ScanLineState.choose]), isFalse);
      expect(canImportAll([ScanLineState.added]), isFalse);
    });

    test('the discount comes from the unit price and the nett line amount', () {
      final price = InvoicePrice.read(quantity: 4, unitPrice: 25, amount: 80);
      expect(price.discountPercent, 20);
      expect(price.nett, 20);
      expect(InvoicePrice.read(quantity: 2, unitPrice: null, amount: 30).unitPrice, 15);
      expect(InvoicePrice.read(quantity: 2, unitPrice: 10, amount: 30).discountPercent, 0);
    });

    test('cost is nett divided by quantity, in the local currency', () {
      expect(costFromInvoice(amount: 27, quantity: 3, exchRate: 1.35), 12.15);
      expect(costFromInvoice(amount: null, quantity: null, nettEach: 8, exchRate: 1), 8);
      expect(costFromInvoice(amount: null, quantity: 0, exchRate: 1), isNull);
    });

    test('invoice dates are read day first', () {
      expect(parseInvoiceDate('03/04/2026'), DateTime(2026, 4, 3));
      expect(parseInvoiceDate('2026-12-20'), DateTime(2026, 12, 20));
      expect(parseInvoiceDate('28 Dec 2026'), DateTime(2026, 12, 28));
      expect(parseInvoiceDate('Dec 28, 2026'), DateTime(2026, 12, 28));
      expect(parseInvoiceDate('31/02/2026'), isNull);
    });

    testWidgets('a scan fills the invoice and Import all adds every exact match at the invoice price', (tester) async {
      final repo = _FakeRepo([_line('PO1', 1, due: 5), _line('PO2', 1, code: 'P2', due: 1)]);
      await _open(tester, repo, scan: _scan([
        _scanLine('BP1', qty: 2, products: ['P1']),
        _scanLine('BP2', amount: 9, products: ['P2']),
      ], subtotal: 29));
      expect(find.byKey(const Key('invoice_scanned')), findsOneWidget);
      expect(tester.widget<TextField>(find.byKey(const Key('invoice_no'))).controller!.text, 'INV9');
      expect(_gst(tester), '2.61');
      await tester.tap(find.text('Next: add items'));
      await tester.pumpAndSettle();

      expect(find.text('Invoice lines'), findsOneWidget);
      expect(find.text('Matched'), findsNWidgets(2));
      await tester.tap(find.byKey(const Key('scan_import_all')));
      await tester.pumpAndSettle();

      expect(find.byType(ScanImportPage), findsNothing);
      expect(find.text('Items match the invoice subtotal'), findsOneWidget);
      expect(_canComplete(tester), isTrue);
    });

    testWidgets('a line not found is chosen from the catalogue, and Import all waits for it', (tester) async {
      final repo = _FakeRepo([_line('PO1', 1)]);
      await _open(tester, repo, scan: _scan([
        _scanLine('BP1', products: ['P1']),
        {..._scanLine('BNEW'), 'description': 'BNEW'},
      ], subtotal: 20));
      await tester.tap(find.text('Next: add items'));
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(find.byKey(const Key('scan_import_all'))).onPressed, isNull);
      expect(find.text('Not found'), findsOneWidget);

      await tester.tap(find.byKey(const Key('scan_line_1')));
      await tester.pumpAndSettle();
      expect(find.text('No product has the code BNEW. Search for it, or add it as a new product.'), findsOneWidget);
      await _tap(tester, 'Unordered book');
      await _tap(tester, 'Add item');
      expect(find.text('Not on an open order, and not linked to this supplier.'), findsOneWidget);

      repo.price = (price: 10.0, discInd: '%', discVal: 0.0, currCode: 'USD');
      await tester.tap(find.byKey(const Key('scan_line_1')));
      await tester.pumpAndSettle();
      await _tap(tester, 'Add item');
      expect(find.text('Added'), findsOneWidget);
      // The other line is still an exact match, so Import all adds it.
      await tester.tap(find.byKey(const Key('scan_import_all')));
      await tester.pumpAndSettle();
      expect(find.text('Items match the invoice subtotal'), findsOneWidget);
    });

    testWidgets('a new product says the lookup found nothing, works out the cost and links the supplier', (tester) async {
      final repo = _FakeRepo([]);
      tester.view.physicalSize = const Size(420, 1500);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final item = _scan([_scanLine('9780140328721', qty: 3, unit: 10, amount: 27)]).lines.single;
      ScanProduct? made;
      await tester.pumpWidget(ProviderScope(
        overrides: [
          receiveRepositoryProvider.overrideWithValue(repo),
          bookLookupProvider.overrideWithValue(_Books()),
          gstRateProvider('BAS').overrideWith((ref) async => 9.0),
        ],
        child: MaterialApp(
          home: Builder(builder: (context) => TextButton(
            onPressed: () async => made = await Navigator.of(context).push<ScanProduct>(MaterialPageRoute(
              builder: (_) => NewProductPage(item: item, context: (
                companyId: 'BAS', userId: 'SAM', suppCode: 'S1', currCode: 'USD', localCurrency: 'SGD', exchRate: 1.35,
              )),
            )),
            child: const Text('go'),
          )),
        ),
      ));
      await _tap(tester, 'go');
      expect(find.text('Not found on Google Books or ISBNdb. Enter the details.'), findsOneWidget);
      expect(tester.widget<TextField>(find.byKey(const Key('new_cost'))).controller!.text, '12.15');

      await tester.tap(find.byKey(const Key('new_add')));
      await tester.pumpAndSettle();
      expect(find.text('Enter a title, the selling price and the cost.'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('new_price')), '21.80');
      await tester.tap(find.byKey(const Key('new_add')));
      await tester.pumpAndSettle();
      expect(find.text('Add this product?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Add product').last);
      await tester.pumpAndSettle();

      expect(repo.product, containsPair('productCode', 'B2612001'));
      expect(repo.product, containsPair('productIsbn13', '9780140328721'));
      expect(repo.product, containsPair('productCost', 12.15));
      expect(repo.product, containsPair('productPriceWogst', 20.0));
      expect(repo.product!.containsKey('prodImage'), isFalse);
      expect(repo.product!['suppliers'], [
        {'suppCode': 'S1', 'defaultYN': true, 'suppPrice': 10.0, 'discInd': '%', 'discVal': 10.0},
      ]);
      expect(made?.productCode, 'B2612001');
    });
  });
}
