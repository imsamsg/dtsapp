// test/features/stock_pick/presentation/stock_pick_form_page_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:dtsretail_app/core/widgets/scanned_items_panel.dart';
import 'package:dtsretail_app/core/services/barcode_scanner_service.dart';
import 'package:dtsretail_app/features/authentication/domain/entities/auth_session.dart';
import 'package:dtsretail_app/features/authentication/presentation/providers/auth_providers.dart';
import 'package:dtsretail_app/features/product/domain/entities/product.dart';
import 'package:dtsretail_app/features/product/domain/repository/product_repository.dart';
import 'package:dtsretail_app/features/product/presentation/providers/product_providers.dart';
import 'package:dtsretail_app/features/stock_pick/domain/entities/stock_pick.dart';
import 'package:dtsretail_app/features/stock_pick/domain/entities/stock_pick_line.dart';
import 'package:dtsretail_app/features/stock_pick/domain/repository/stock_pick_repository.dart';
import 'package:dtsretail_app/features/stock_pick/presentation/pages/stock_pick_form_page.dart';
import 'package:dtsretail_app/features/stock_pick/presentation/pages/stock_pick_list_page.dart';
import 'package:dtsretail_app/features/stock_pick/presentation/providers/stock_pick_providers.dart';
import 'package:dtsretail_app/features/stock_pick/presentation/widgets/stock_pick_line_card.dart';
import 'package:dtsretail_app/shared/warehouse/current_warehouse.dart';
import 'package:dtsretail_app/shared/warehouse/warehouse.dart';
import 'package:dtsretail_app/shared/warehouse/warehouse_providers.dart';

const _warehouses = [
  Warehouse(code: 'BBPOS', description: 'Main Warehouse', branchCode: 'BAS1'),
  Warehouse(code: 'BBPOS2', description: 'Overflow Warehouse', branchCode: 'BAS2'),
];

class _FakeStockPickRepository implements StockPickRepository {
  _FakeStockPickRepository(this._byId);

  final Map<String, StockPick> _byId;
  final List<Map<String, Object?>> updateCalls = [];
  final List<Map<String, Object?>> createCalls = [];
  String? lastWarehouse;

  @override
  Future<StockPickSearchResult> search({
    required String companyId,
    required String branchId,
    String? status,
    String? warehouse,
    String? search,
    int page = 0,
    int size = 20,
  }) async {
    lastWarehouse = warehouse;
    return StockPickSearchResult(items: _byId.values.toList(), totalElements: _byId.length, totalPages: 1);
  }

  @override
  Future<StockPick> getDetail({required String companyId, required String branchId, required String stockPickId}) async {
    final found = _byId[stockPickId];
    if (found == null) throw StateError('No fixture for $stockPickId');
    return found;
  }

  @override
  Future<StockPick> create({
    required String companyId,
    required String branchId,
    required String whseCode,
    required List<StockPickLine> lines,
  }) async {
    createCalls.add({'companyId': companyId, 'branchId': branchId, 'whseCode': whseCode, 'lines': lines});
    return _byId['IP_NEW'] = StockPick(
      companyId: companyId,
      branchId: branchId,
      stockPickId: 'IP_NEW',
      status: 'OPEN',
      whseCode: whseCode,
      stockPickDate: '2026-07-24',
      totalItems: lines.length,
      totalQty: lines.fold(0, (sum, line) => sum + line.qty),
      totalNettPrice: 0,
      totalNettCost: 0,
      dateUpdated: '2026-07-24T00:00:00',
      lines: lines,
    );
  }

  @override
  Future<StockPick> update({
    required String companyId,
    required String branchId,
    required String stockPickId,
    required String whseCode,
    required List<StockPickLine> lines,
  }) async {
    updateCalls.add({'companyId': companyId, 'branchId': branchId, 'stockPickId': stockPickId, 'whseCode': whseCode, 'lines': lines});
    return _byId[stockPickId] = StockPick(
      companyId: companyId,
      branchId: branchId,
      stockPickId: stockPickId,
      status: 'OPEN',
      whseCode: whseCode,
      stockPickDate: '2026-07-24',
      totalItems: lines.length,
      totalQty: lines.fold(0, (sum, line) => sum + line.qty),
      totalNettPrice: 0,
      totalNettCost: 0,
      dateUpdated: '2026-07-24T00:00:00',
      lines: lines,
    );
  }

  @override
  Future<void> delete({required String companyId, required String branchId, required String stockPickId}) {
    throw UnimplementedError();
  }
}

class _FakeBarcodeScannerService implements BarcodeScannerService {
  _FakeBarcodeScannerService(this.barcode);
  final String barcode;

  @override
  Future<String?> scan(BuildContext context) async => barcode;

  @override
  Future<void> scanMany(
    BuildContext context, {
    required String title,
    required Future<ScanOutcome> Function(String code) onCode,
  }) async => onCode(barcode);
}

class _FakeProductRepository implements ProductRepository {
  _FakeProductRepository(this._product);
  final Product _product;

  @override
  Future<ProductSearchResult> search({
    required String companyId,
    String? searchString,
    int searchKey = 0,
    int page = 0,
    int size = 20,
    String sortBy = 'productCode',
    String sortDirection = 'asc',
  }) async {
    // Key 3 is the title on the server, where a scanned number finds nothing.
    if (searchKey == 3) return const ProductSearchResult(items: [], totalElements: 0, totalPages: 0);
    return ProductSearchResult(items: [_product], totalElements: 1, totalPages: 1);
  }

  @override
  Future<Product> getDetail({required String companyId, required String productTypeCode, required String productCode}) async {
    return _product;
  }
}

const _scannedProduct = Product(
  companyId: 'BAS',
  productTypeCode: 'BOOK',
  productCode: 'P002',
  productBarcode: '1234567890',
  productTitle: 'Scanned Product',
  productBrand: 'Acme',
  isEnabled: true,
  isDiscontinued: false,
  priceWithGst: 12,
  priceWithoutGst: 11,
  cost: 6,
  uom: 'EA',
  qtyOnHand: 50,
);

const _existingLine = StockPickLine(
  productCode: 'P001',
  productTypeCode: 'BOOK',
  productTitle: 'Existing Product',
  priceWithGst: 10,
  cost: 5,
  qty: 3,
);

const _openPick = StockPick(
  companyId: 'BAS',
  branchId: 'BAS1',
  stockPickId: 'IP001',
  status: 'OPEN',
  whseCode: 'BBPOS',
  stockPickDate: '2026-07-24',
  totalItems: 1,
  totalQty: 3,
  totalNettPrice: 30,
  totalNettCost: 15,
  dateUpdated: '2026-07-24T10:00:00',
  lines: [_existingLine],
);

const _closedPick = StockPick(
  companyId: 'BAS',
  branchId: 'BAS1',
  stockPickId: 'IP002',
  status: 'CLOSED',
  whseCode: 'BBPOS',
  stockPickDate: '2026-07-24',
  totalItems: 1,
  totalQty: 3,
  totalNettPrice: 30,
  totalNettCost: 15,
  dateUpdated: '2026-07-24T10:00:00',
  lines: [_existingLine],
);

/// Opens [form] over the stand-in for the list, where a save comes back to.
Widget _app(Widget form, {bool watchDetail = false}) => MaterialApp.router(
  routerConfig: GoRouter(
    initialLocation: '/stock-picks',
    routes: [
      GoRoute(path: '/stock-picks', builder: (_, _) => _ScreenBehindForm(watchDetail: watchDetail)),
      GoRoute(path: '/form', builder: (_, _) => form),
    ],
  ),
);

/// Stands in for the list and detail screens underneath the form: both keep
/// watching their providers while the form is open on top.
class _ScreenBehindForm extends ConsumerWidget {
  const _ScreenBehindForm({this.watchDetail = false});

  final bool watchDetail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(stockPickSearchProvider(const StockPickSearchQuery(companyId: 'BAS', branchId: 'BAS1')));
    final detail = watchDetail
        ? ref.watch(stockPickDetailProvider((companyId: 'BAS', branchId: 'BAS1', stockPickId: 'IP001')))
        : null;
    return Scaffold(
      body: Column(
        children: [
          Text('list: ${list.value?.items.map((pick) => '${pick.stockPickId}=${pick.totalQty}').join(',')}'),
          Text('detail: ${detail?.value?.totalQty}'),
          TextButton(
            onPressed: () => context.push('/form'),
            child: const Text('Open form'),
          ),
        ],
      ),
    );
  }
}

void main() {
  group('StockPickFormPage', () {
    testWidgets('saving an edit refreshes the detail and list screens behind the form', (tester) async {
      final fakeRepo = _FakeStockPickRepository({'IP001': _openPick});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            stockPickRepositoryProvider.overrideWithValue(fakeRepo),
            warehousesProvider('BAS').overrideWith((ref) async => _warehouses),
            authStateProvider.overrideWith((ref) => _FakeAuthStateNotifier(_authenticatedState(), _ReadOnlyRef(container))),
          ],
          child: _app(
            const StockPickFormPage(companyId: 'BAS', branchId: 'BAS1', stockPickId: 'IP001'),
            watchDetail: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('detail: 3.0'), findsOneWidget);
      expect(find.text('list: IP001=3.0'), findsOneWidget);

      await tester.tap(find.text('Open form'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Increase quantity'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save pick'));
      await tester.pumpAndSettle();
      // Stays on the pick; back shows the screens behind it.
      expect(find.text('Save pick'), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();

      expect(find.text('detail: 4.0'), findsOneWidget);
      expect(find.text('list: IP001=4.0'), findsOneWidget);
    });

    testWidgets('saving a new pick adds it to the list behind the form', (tester) async {
      final fakeRepo = _FakeStockPickRepository({});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            stockPickRepositoryProvider.overrideWithValue(fakeRepo),
            productRepositoryProvider.overrideWithValue(_FakeProductRepository(_scannedProduct)),
            barcodeScannerServiceProvider.overrideWithValue(_FakeBarcodeScannerService('1234567890')),
            warehousesProvider('BAS').overrideWith((ref) async => _warehouses),
            authStateProvider.overrideWith((ref) => _FakeAuthStateNotifier(_authenticatedState(), _ReadOnlyRef(container))),
          ],
          child: _app(const StockPickFormPage(whseCode: 'BBPOS')),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open form'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Scan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save pick'));
      await tester.pumpAndSettle();
      // Stays on the pick; back shows the screens behind it.
      expect(find.text('Save pick'), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();

      expect(find.text('list: IP_NEW=1.0'), findsOneWidget);
    });

    testWidgets('saving a new pick stays on it with its number, and saving again updates it', (tester) async {
      final fakeRepo = _FakeStockPickRepository({});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            stockPickRepositoryProvider.overrideWithValue(fakeRepo),
            productRepositoryProvider.overrideWithValue(_FakeProductRepository(_scannedProduct)),
            barcodeScannerServiceProvider.overrideWithValue(_FakeBarcodeScannerService('1234567890')),
            warehousesProvider('BAS').overrideWith((ref) async => _warehouses),
            authStateProvider.overrideWith((ref) => _FakeAuthStateNotifier(_authenticatedState(), _ReadOnlyRef(container))),
            // The list is showing another warehouse.
            currentWarehouseProvider.overrideWith((ref) => 'BBPOS2'),
          ],
          child: MaterialApp.router(
            routerConfig: GoRouter(
              routes: [
                GoRoute(
                  path: '/',
                  builder: (context, _) =>
                      TextButton(onPressed: () => context.push('/form'), child: const Text('Start pick')),
                ),
                GoRoute(path: '/form', builder: (_, _) => const StockPickFormPage(whseCode: 'BBPOS')),
                GoRoute(path: '/stock-picks', builder: (_, _) => const StockPickListPage()),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start pick'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Scan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save pick'));
      await tester.pumpAndSettle();

      expect(find.byType(StockPickListPage), findsNothing);
      expect(find.textContaining('IP_NEW · BBPOS'), findsOneWidget);
      expect(find.text('Pick IP_NEW saved'), findsOneWidget);
      expect(find.text('1 item · Qty 1'), findsOneWidget);
      expect(find.text('Scanned Product'), findsOneWidget);
      expect(fakeRepo.createCalls, hasLength(1));

      await tester.pumpAndSettle(const Duration(seconds: 5));
      await tester.tap(find.text('Save pick'));
      await tester.pumpAndSettle();
      expect(fakeRepo.createCalls, hasLength(1));
      expect(fakeRepo.updateCalls.single['stockPickId'], 'IP_NEW');
      expect(fakeRepo.updateCalls.single['whseCode'], 'BBPOS');
    });

    testWidgets('create mode without a whseCode shows a defensive error and no form', (tester) async {
      final fakeRepo = _FakeStockPickRepository({});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            stockPickRepositoryProvider.overrideWithValue(fakeRepo),
            authStateProvider.overrideWith((ref) => _FakeAuthStateNotifier(_authenticatedState(), _ReadOnlyRef(container))),
          ],
          child: const MaterialApp(home: StockPickFormPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No warehouse was selected. Please start again from Stock Picks.'), findsOneWidget);
      expect(find.text('Save pick'), findsNothing);
      expect(fakeRepo.createCalls, isEmpty);
    });

    testWidgets('create mode with a whseCode shows the warehouse read-only and blocks submission with no lines', (tester) async {
      final fakeRepo = _FakeStockPickRepository({});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            stockPickRepositoryProvider.overrideWithValue(fakeRepo),
            warehousesProvider('BAS').overrideWith((ref) async => _warehouses),
            authStateProvider.overrideWith((ref) => _FakeAuthStateNotifier(_authenticatedState(), _ReadOnlyRef(container))),
          ],
          child: const MaterialApp(home: StockPickFormPage(whseCode: 'BBPOS')),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Stock pick'), findsOneWidget);
      expect(find.textContaining('BBPOS · Main Warehouse'), findsOneWidget);

      final save = find.ancestor(of: find.text('Save pick'), matching: find.bySubtype<ButtonStyleButton>());
      expect(tester.widget<ButtonStyleButton>(save).enabled, isFalse);
      expect(fakeRepo.createCalls, isEmpty);
    });

    testWidgets('edit mode loads an OPEN pick and submits an update', (tester) async {
      final fakeRepo = _FakeStockPickRepository({'IP001': _openPick});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            stockPickRepositoryProvider.overrideWithValue(fakeRepo),
            warehousesProvider('BAS').overrideWith((ref) async => _warehouses),
            authStateProvider.overrideWith((ref) => _FakeAuthStateNotifier(_authenticatedState(), _ReadOnlyRef(container))),
          ],
          child: _app(const StockPickFormPage(companyId: 'BAS', branchId: 'BAS1', stockPickId: 'IP001')),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open form'));
      await tester.pumpAndSettle();

      expect(find.text('Existing Product'), findsOneWidget);
      expect(find.text('Stock pick'), findsOneWidget);
      expect(find.textContaining('BBPOS · Main Warehouse'), findsOneWidget);

      await tester.tap(find.text('Save pick'));
      await tester.pumpAndSettle();

      expect(fakeRepo.updateCalls, hasLength(1));
      expect(fakeRepo.updateCalls.single['stockPickId'], 'IP001');
      expect(fakeRepo.updateCalls.single['whseCode'], 'BBPOS');
      expect(find.text('Save pick'), findsOneWidget);
    });

    testWidgets('edit mode blocks editing a pick that is no longer OPEN', (tester) async {
      final fakeRepo = _FakeStockPickRepository({'IP002': _closedPick});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            stockPickRepositoryProvider.overrideWithValue(fakeRepo),
            authStateProvider.overrideWith((ref) => _FakeAuthStateNotifier(_authenticatedState(), _ReadOnlyRef(container))),
          ],
          child: const MaterialApp(
            home: StockPickFormPage(companyId: 'BAS', branchId: 'BAS1', stockPickId: 'IP002'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('This pick has already been CLOSED and can no longer be edited.'), findsOneWidget);
      expect(find.text('Save pick'), findsNothing);
      expect(find.text('Scan'), findsNothing);
      expect(fakeRepo.updateCalls, isEmpty);
    });

    testWidgets('scanning the same product twice merges into one line instead of duplicating it', (tester) async {
      final fakeRepo = _FakeStockPickRepository({});
      final fakeProductRepo = _FakeProductRepository(_scannedProduct);
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            stockPickRepositoryProvider.overrideWithValue(fakeRepo),
            productRepositoryProvider.overrideWithValue(fakeProductRepo),
            barcodeScannerServiceProvider.overrideWithValue(_FakeBarcodeScannerService('1234567890')),
            warehousesProvider('BAS').overrideWith((ref) async => _warehouses),
            authStateProvider.overrideWith((ref) => _FakeAuthStateNotifier(_authenticatedState(), _ReadOnlyRef(container))),
          ],
          child: const MaterialApp(home: StockPickFormPage(whseCode: 'BBPOS')),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Scan'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_inCard('Scanned Product'), findsOneWidget);
      expect(_total('total_qty', '1'), findsOneWidget);

      await tester.tap(find.text('Scan'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_inCard('Scanned Product'), findsOneWidget);
      expect(_total('total_items', '1'), findsOneWidget);
      expect(_total('total_qty', '2'), findsOneWidget);
      expect(_total('total_price', r'$24.00'), findsOneWidget);
    });

    testWidgets('a barcode sent by a hardware scanner adds the item and empties the box', (tester) async {
      final repo = await _pumpEdit(tester);
      final box = find.byKey(const Key('filter_items'));
      await tester.enterText(box, '1234567890');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      expect(find.text('Item added'), findsOneWidget);
      expect(_titles(tester), ['Scanned Product', 'Second Product', 'Existing Product']);
      expect(tester.widget<TextField>(box).controller!.text, isEmpty);
      expect(repo.updateCalls, isEmpty);
    });

    testWidgets('picking the same product twice via the picker merges into one line', (tester) async {
      final fakeRepo = _FakeStockPickRepository({});
      final fakeProductRepo = _FakeProductRepository(_scannedProduct);
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            stockPickRepositoryProvider.overrideWithValue(fakeRepo),
            productRepositoryProvider.overrideWithValue(fakeProductRepo),
            warehousesProvider('BAS').overrideWith((ref) async => _warehouses),
            authStateProvider.overrideWith((ref) => _FakeAuthStateNotifier(_authenticatedState(), _ReadOnlyRef(container))),
          ],
          child: const MaterialApp(home: StockPickFormPage(whseCode: 'BBPOS')),
        ),
      );
      await tester.pumpAndSettle();

      // Nothing added matches, so the search offers all products.
      await tester.enterText(find.byKey(const Key('filter_items')), 'anything');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Search all products for "anything"'));
      await tester.pumpAndSettle();


      await tester.tap(find.text('Scanned Product').first);
      await tester.pump();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Scanned Product').first);
      await tester.pump();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Done · 2 added'));
      await tester.pumpAndSettle();

      expect(_inCard('Scanned Product'), findsOneWidget);
      expect(_total('total_qty', '2'), findsOneWidget);
    });

    testWidgets('a scanned item goes to the top, outlined, and clears the search', (tester) async {
      await _pumpEdit(tester);
      expect(_titles(tester), ['Second Product', 'Existing Product']);

      await tester.enterText(find.byKey(const Key('filter_items')), 'second');
      await tester.pumpAndSettle();
      expect(_titles(tester), ['Second Product']);
      expect(find.text('1 of 2 items'), findsOneWidget);
      // The totals stay those of the whole pick.
      expect(_total('total_items', '2'), findsOneWidget);

      await tester.tap(find.text('Scan'));
      await tester.pumpAndSettle();
      expect(_titles(tester), ['Scanned Product', 'Second Product', 'Existing Product']);
      final cards = tester.widgetList<StockPickLineCard>(find.byType(StockPickLineCard)).toList();
      expect(cards.map((card) => card.isLatest), [true, false, false]);
    });

    testWidgets('the search finds an added item by barcode and says when nothing matches', (tester) async {
      await _pumpEdit(tester);
      await tester.enterText(find.byKey(const Key('filter_items')), '9780');
      await tester.pumpAndSettle();
      expect(_titles(tester), ['Second Product']);

      await tester.enterText(find.byKey(const Key('filter_items')), 'zzz');
      await tester.pumpAndSettle();
      expect(find.text('No added item matches "zzz"'), findsOneWidget);

      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();
      expect(_titles(tester), hasLength(2));
    });

    testWidgets('swiping left removes an item and Undo puts it back', (tester) async {
      final repo = await _pumpEdit(tester);
      expect(_total('total_price', r'$50.00'), findsOneWidget);

      await tester.drag(find.text('Existing Product'), const Offset(-600, 0));
      await tester.pumpAndSettle();
      expect(_titles(tester), ['Second Product']);
      expect(_total('total_price', r'$20.00'), findsOneWidget);

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(_titles(tester), ['Second Product', 'Existing Product']);

      await tester.drag(find.text('Existing Product'), const Offset(-600, 0));
      await tester.pumpAndSettle(const Duration(seconds: 5));
      await tester.tap(find.text('Save pick'));
      await tester.pumpAndSettle();
      final saved = repo.updateCalls.single['lines']! as List<StockPickLine>;
      expect(saved.map((line) => line.productCode), ['P009']);
    });
  });
}

const _secondLine = StockPickLine(
  productCode: 'P009',
  productTypeCode: 'BOOK',
  productTitle: 'Second Product',
  priceWithGst: 20,
  cost: 5,
  qty: 1,
  barcode: '9780001',
);

/// The form on a phone, editing a pick that holds two items.
Future<_FakeStockPickRepository> _pumpEdit(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repo = _FakeStockPickRepository({
    'IP001': const StockPick(
      companyId: 'BAS',
      branchId: 'BAS1',
      stockPickId: 'IP001',
      status: 'OPEN',
      whseCode: 'BBPOS',
      stockPickDate: '2026-07-24',
      totalItems: 2,
      totalQty: 4,
      totalNettPrice: 50,
      totalNettCost: 20,
      dateUpdated: '2026-07-24T10:00:00',
      lines: [_existingLine, _secondLine],
    ),
  });
  final container = ProviderContainer();
  addTearDown(container.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        stockPickRepositoryProvider.overrideWithValue(repo),
        productRepositoryProvider.overrideWithValue(_FakeProductRepository(_scannedProduct)),
        barcodeScannerServiceProvider.overrideWithValue(_FakeBarcodeScannerService('1234567890')),
        warehousesProvider('BAS').overrideWith((ref) async => _warehouses),
        authStateProvider.overrideWith((ref) => _FakeAuthStateNotifier(_authenticatedState(), _ReadOnlyRef(container))),
      ],
      child: _app(const StockPickFormPage(companyId: 'BAS', branchId: 'BAS1', stockPickId: 'IP001')),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Open form'));
  await tester.pumpAndSettle();
  return repo;
}

List<String> _titles(WidgetTester tester) =>
    tester.widgetList<StockPickLineCard>(find.byType(StockPickLineCard)).map((card) => card.line.productTitle).toList();

Finder _inCard(String text) => find.descendant(of: find.byType(StockPickLineCard), matching: find.text(text));

Finder _total(String key, String value) => find.descendant(of: find.byKey(Key(key)), matching: find.text(value));

AuthAuthenticated _authenticatedState() {
  return AuthAuthenticated(
    AuthSession(
      loginId: 'SAM',
      firstName: 'Sam',
      lastName: 'Tan',
      fullName: 'Sam Tan',
      companyId: 'BAS',
      branchId: 'BAS1',
      roleName: 'STAFF',
      features: const ['STOCK_PICK'],
      accessToken: 'a',
      refreshToken: 'r',
      accessTokenExpiresAt: DateTime.now().add(const Duration(minutes: 10)),
    ),
  );
}

class _FakeAuthStateNotifier extends AuthStateNotifier {
  _FakeAuthStateNotifier(AuthState initial, Ref ref) : super(ref) {
    state = initial;
  }

  @override
  Future<void> restoreSession() async {}
}

class _ReadOnlyRef implements Ref {
  _ReadOnlyRef(this._container);

  final ProviderContainer _container;

  @override
  T read<T>(ProviderListenable<T> provider) => _container.read(provider);

  @override
  dynamic noSuchMethod(Invocation invocation) {
    throw UnsupportedError(
      'Unexpected Ref member invoked on test stub: ${invocation.memberName}. Only read() is supported.',
    );
  }
}
