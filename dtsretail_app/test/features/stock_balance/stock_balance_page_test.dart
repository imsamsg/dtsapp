import 'package:dtsretail_app/features/authentication/domain/entities/auth_session.dart';
import 'package:dtsretail_app/features/authentication/presentation/providers/auth_providers.dart';
import 'package:dtsretail_app/features/stock_balance/data/stock_balance_api.dart';
import 'package:dtsretail_app/features/stock_balance/domain/stock_balance.dart';
import 'package:dtsretail_app/features/stock_balance/domain/stock_history.dart';
import 'package:dtsretail_app/features/stock_balance/presentation/stock_balance_page.dart';
import 'package:dtsretail_app/features/stock_balance/presentation/stock_balance_providers.dart';
import 'package:dtsretail_app/features/stock_balance/presentation/stock_item_view.dart';
import 'package:dtsretail_app/shared/warehouse/current_warehouse.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _harbour = ProductBalance(
  companyId: 'BAS',
  productTypeCode: 'BOOK',
  productCode: 'BK1',
  title: 'The Harbour Clockmaker',
  barcode: '9789810912345',
  imageUrl: null,
  onHand: 42,
  available: 39,
  warehouses: [WarehouseQty(code: 'MAIN', onHand: 28, minimum: 10), WarehouseQty(code: 'BR1', onHand: 14)],
);

class _FakeApi extends StockBalanceApi {
  _FakeApi() : super(Dio());

  final queries = <StockQuery>[];

  @override
  Future<ProductBalancePage> search(StockQuery query, {int page = 0}) async {
    queries.add(query);
    final items = query.filter == StockFilter.low ? const <ProductBalance>[] : const [_harbour];
    return ProductBalancePage(items: items, total: items.length, isLast: true);
  }

  @override
  Future<StockItem> item({required String companyId, required String productTypeCode, required String productCode}) async =>
      const StockItem(
        title: 'The Harbour Clockmaker',
        barcode: '9789810912345',
        publisher: 'Tidewater Press',
        imageUrl: null,
        total: StockFigures(onHand: 42, available: 39, incoming: 12),
        warehouses: {
          'MAIN': StockFigures(onHand: 28, available: 25, incoming: 12, minimum: 10),
          'BR1': StockFigures(onHand: 14, available: 14, incoming: 0),
        },
      );

  @override
  Future<List<StockLedgerLine>> ledger({
    required String companyId,
    required String productTypeCode,
    required String productCode,
  }) async => [
    _line('POS', '2026-12-29', 'BR1', -2, 'T0112290047'),
    _line('RR', '2026-12-27', 'MAIN', 24, 'RR2612-0018'),
    _line('SO', '2026-12-24', 'MAIN', -6, 'SI2612-0107'),
  ];
}

StockLedgerLine _line(String type, String date, String warehouse, int change, String id) => (
  type: type,
  date: DateTime.parse(date),
  enteredAt: null,
  documentNo: id,
  transId: id,
  lineNo: 1,
  warehouse: warehouse,
  change: change,
  reference: '',
  enteredBy: 'SAM',
);

class _Auth extends StateNotifier<AuthState> implements AuthStateNotifier {
  _Auth()
    : super(
        AuthAuthenticated(
          AuthSession(
            loginId: 'SAM',
            firstName: 'Sam',
            lastName: 'Tan',
            fullName: 'Sam Tan',
            companyId: 'BAS',
            branchId: 'BAS1',
            roleName: 'STAFF',
            features: const [],
            accessToken: 'a',
            refreshToken: 'r',
            accessTokenExpiresAt: DateTime(2100),
          ),
        ),
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _FakeApi api;

  setUp(() {
    SharedPreferences.setMockInitialValues({'guided_tour_done_v1': true});
    api = _FakeApi();
  });

  Future<ProviderContainer> pump(WidgetTester tester, Widget home, {Size size = const Size(400, 1600)}) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = ProviderContainer(
      overrides: [
        authStateProvider.overrideWith((ref) => _Auth()),
        stockBalanceApiProvider.overrideWithValue(api),
        stockTodayProvider.overrideWithValue(DateTime(2026, 12, 29, 17)),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: MaterialApp(home: home)));
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('lists products with their warehouses and filters by level', (tester) async {
    await pump(tester, const StockBalancePage());
    expect(find.text('The Harbour Clockmaker'), findsOneWidget);
    expect(find.text('42'), findsOneWidget);
    expect(find.text('1 product'), findsOneWidget);

    await tester.tap(find.text('Low'));
    await tester.pumpAndSettle();
    expect(api.queries.last.filter, StockFilter.low);
    expect(find.text('No products found'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('stock-search')), 'harbour');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(api.queries.last.text, 'harbour');
  });

  testWidgets('shows the balance, timeline and transactions, and narrows them to a warehouse', (tester) async {
    final container = await pump(tester, const Scaffold(body: StockItemView(product: _harbour)));
    expect(find.text('Tidewater Press', findRichText: true), findsNothing);
    expect(find.text('BOOK · Tidewater Press'), findsOneWidget);
    expect(find.text('16–29 Dec'), findsOneWidget);
    expect(find.text('POS Sale'), findsOneWidget);
    expect(find.text('BR1 14'), findsOneWidget);
    expect(find.text('Today, 29 Dec'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel(RegExp(r'^MAIN, 28 on hand')));
    await tester.pumpAndSettle();
    expect(container.read(currentWarehouseProvider), 'MAIN');
    expect(find.text('Transactions in MAIN'), findsOneWidget);
    expect(find.text('POS Sale'), findsNothing);
    expect(find.text('Balance 28'), findsOneWidget);

    await tester.tap(find.text('Receipt'));
    await tester.pumpAndSettle();
    expect(find.text('Sales Invoice'), findsNothing);
    expect(find.text('Goods Receiving'), findsOneWidget);

    await tester.tap(find.text('Goods Receiving'));
    await tester.pumpAndSettle();
    expect(find.text('Moved in'), findsOneWidget);
    expect(find.text('SAM'), findsOneWidget);
  });
}
