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
import 'package:dtsretail_app/features/stock_count/domain/entities/stock_count.dart';
import 'package:dtsretail_app/features/stock_count/domain/entities/stock_count_line.dart';
import 'package:dtsretail_app/features/stock_count/domain/repository/stock_count_repository.dart';
import 'package:dtsretail_app/features/stock_count/presentation/pages/stock_count_form_page.dart';
import 'package:dtsretail_app/features/stock_count/presentation/providers/stock_count_providers.dart';
import 'package:dtsretail_app/features/stock_count/presentation/widgets/stock_count_line_card.dart';
import 'package:dtsretail_app/shared/warehouse/warehouse.dart';
import 'package:dtsretail_app/shared/warehouse/warehouse_providers.dart';

const _warehouses = [
  Warehouse(code: 'BBPOS', description: 'Main Warehouse', branchCode: 'BAS1'),
  Warehouse(code: 'BBPOS2', description: 'Overflow Warehouse', branchCode: 'BAS2'),
];

/// Every product has 3 on hand.
Future<double> _onHand({
  required String companyId,
  required String branchId,
  required String warehouseCode,
  required String productTypeCode,
  required String productCode,
}) async => 3;

/// Fake repository whose `getDetail` responses are keyed by `stockcntId`, so
/// individual tests can point at an OPEN or a non-OPEN fixture, and whose
/// `update`/`create` calls are recorded for assertions.
class _FakeStockCountRepository implements StockCountRepository {
  final List<String> actions = [];

  @override
  Future<void> approve({required String companyId, required String branchId, required String stockcntId, required String userId}) async =>
      refuseApprove ? throw StateError('no permission') : actions.add('approve $stockcntId');

  @override
  Future<void> postStock({required String companyId, required String branchId, required String stockcntId, required String userId}) async =>
      actions.add('post $stockcntId');

  _FakeStockCountRepository(this._byId);

  final Map<String, StockCount> _byId;
  final List<Map<String, Object?>> updateCalls = [];
  final List<Map<String, Object?>> createCalls = [];
  bool refuseApprove = false;

  @override
  Future<StockCountSearchResult> search({
    required String companyId,
    required String branchId,
    String? status,
    String? warehouse,
    String? search,
    int page = 0,
    int size = 20,
  }) async {
    return const StockCountSearchResult(items: [], totalElements: 0, totalPages: 0);
  }

  @override
  Future<StockCount> getDetail({required String companyId, required String branchId, required String stockcntId}) async {
    final found = _byId[stockcntId];
    if (found == null) throw StateError('No fixture for $stockcntId');
    return found;
  }

  @override
  Future<StockCount> create({
    required String companyId,
    required String branchId,
    required String cntType,
    required String whseCode,
    required List<StockCountLine> lines,
    required String userId,
  }) async {
    createCalls.add({
      'companyId': companyId,
      'branchId': branchId,
      'cntType': cntType,
      'whseCode': whseCode,
      'lines': lines,
      'userId': userId,
    });
    return StockCount(
      companyId: companyId,
      branchId: branchId,
      stockcntId: 'SC_NEW',
      cntType: cntType,
      status: 'OPEN',
      stockcntDate: '2026-07-20',
      whseCode: whseCode,
      totalItems: lines.length,
      totalCountQty: 0,
      totalVarQty: 0,
      dateUpdated: '2026-07-20T00:00:00',
      lines: lines,
    );
  }

  @override
  Future<StockCount> update({
    required String companyId,
    required String branchId,
    required String stockcntId,
    required String cntType,
    required String whseCode,
    required List<StockCountLine> lines,
    required String userId,
  }) async {
    updateCalls.add({
      'companyId': companyId,
      'branchId': branchId,
      'stockcntId': stockcntId,
      'cntType': cntType,
      'whseCode': whseCode,
      'lines': lines,
      'userId': userId,
    });
    return StockCount(
      companyId: companyId,
      branchId: branchId,
      stockcntId: stockcntId,
      cntType: cntType,
      status: 'OPEN',
      stockcntDate: '2026-07-20',
      whseCode: whseCode,
      totalItems: lines.length,
      totalCountQty: 0,
      totalVarQty: 0,
      dateUpdated: '2026-07-20T00:00:00',
      lines: lines,
    );
  }
}

/// Fake [BarcodeScannerService] that returns a fixed barcode instead of
/// pushing the real (untestable, camera-backed) scanner UI.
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

/// Fake [ProductRepository] whose `search` always resolves to the same
/// single product, regardless of the search string passed in — enough to
/// simulate "scanning the same barcode" resolving to the same product twice.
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

const _existingLine = StockCountLine(
  productCode: 'P001',
  productTypeCode: 'BOOK',
  productTitle: 'Existing Product',
  priceWithGst: 10,
  cost: 5,
  countQty: 3,
);

const _openStockCount = StockCount(
  companyId: 'BAS',
  branchId: 'BAS1',
  stockcntId: 'SC001',
  cntType: 'CNT',
  status: 'OPEN',
  stockcntDate: '2020-08-02',
  whseCode: 'BBPOS',
  totalItems: 1,
  totalCountQty: 3,
  totalVarQty: 0,
  dateUpdated: '2020-08-02T10:00:00',
  lines: [_existingLine],
);

const _postedStockCount = StockCount(
  companyId: 'BAS',
  branchId: 'BAS1',
  stockcntId: 'SC002',
  cntType: 'CNT',
  status: 'POSTED',
  stockcntDate: '2020-08-02',
  whseCode: 'BBPOS',
  totalItems: 1,
  totalCountQty: 3,
  totalVarQty: 0,
  dateUpdated: '2020-08-02T10:00:00',
  lines: [_existingLine],
);

void main() {
  group('StockCountFormPage', () {
    testWidgets('create mode without a whseCode shows a defensive error and no form', (tester) async {
      final fakeRepo = _FakeStockCountRepository({});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            stockOnHandProvider.overrideWithValue(_onHand),
            stockCountRepositoryProvider.overrideWithValue(fakeRepo),
            authStateProvider.overrideWith((ref) => _FakeAuthStateNotifier(_authenticatedState(), _ReadOnlyRef(container))),
          ],
          child: const MaterialApp(home: StockCountFormPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No warehouse was selected. Please start again from Stock Counts.'), findsOneWidget);
      expect(find.text('Save draft'), findsNothing);
      expect(fakeRepo.createCalls, isEmpty);
    });

    testWidgets('create mode with a whseCode shows the warehouse read-only and blocks submission with no lines', (tester) async {
      final fakeRepo = _FakeStockCountRepository({});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            stockOnHandProvider.overrideWithValue(_onHand),
            stockCountRepositoryProvider.overrideWithValue(fakeRepo),
            authStateProvider.overrideWith((ref) => _FakeAuthStateNotifier(_authenticatedState(), _ReadOnlyRef(container))),
            warehousesProvider('BAS').overrideWith((ref) async => _warehouses),
          ],
          child: const MaterialApp(home: StockCountFormPage(whseCode: 'BBPOS')),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Stock count'), findsOneWidget);
      expect(find.textContaining('BBPOS · Main Warehouse'), findsOneWidget);

      final save = find.ancestor(of: find.text('Save draft'), matching: find.bySubtype<ButtonStyleButton>());
      expect(tester.widget<ButtonStyleButton>(save).enabled, isFalse);
      expect(fakeRepo.createCalls, isEmpty);
    });

    testWidgets('edit mode loads an OPEN count and submits an update', (tester) async {
      final fakeRepo = _FakeStockCountRepository({'SC001': _openStockCount});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            stockOnHandProvider.overrideWithValue(_onHand),
            stockCountRepositoryProvider.overrideWithValue(fakeRepo),
            authStateProvider.overrideWith((ref) => _FakeAuthStateNotifier(_authenticatedState(), _ReadOnlyRef(container))),
            warehousesProvider('BAS').overrideWith((ref) async => _warehouses),
          ],
          child: MaterialApp.router(
            routerConfig: GoRouter(
              initialLocation: '/stock-counts',
              routes: [
                GoRoute(
                  path: '/stock-counts',
                  builder: (context, _) =>
                      Scaffold(body: TextButton(onPressed: () => context.push('/form'), child: const Text('Open Form'))),
                ),
                GoRoute(
                  path: '/form',
                  builder: (_, _) => const StockCountFormPage(companyId: 'BAS', branchId: 'BAS1', stockcntId: 'SC001'),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Form'));
      await tester.pumpAndSettle();

      // Existing line loaded from the freshly-fetched detail; warehouse now read-only.
      expect(find.text('Existing Product'), findsOneWidget);
      expect(find.text('Stock count'), findsOneWidget);
      expect(find.textContaining('BBPOS · Main Warehouse'), findsOneWidget);

      await tester.tap(find.text('Save draft'));
      await tester.pumpAndSettle();

      expect(fakeRepo.updateCalls, hasLength(1));
      expect(fakeRepo.updateCalls.single['stockcntId'], 'SC001');
      expect(fakeRepo.updateCalls.single['whseCode'], 'BBPOS');
      // A save goes to the count list and names the count.
      expect(find.text('Open Form'), findsOneWidget);
      expect(find.text('Count SC001 saved'), findsOneWidget);
      expect(find.text('1 item · Counted 3'), findsOneWidget);
    });

    testWidgets('edit mode blocks editing a count that is no longer OPEN', (tester) async {
      final fakeRepo = _FakeStockCountRepository({'SC002': _postedStockCount});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            stockOnHandProvider.overrideWithValue(_onHand),
            stockCountRepositoryProvider.overrideWithValue(fakeRepo),
            authStateProvider.overrideWith((ref) => _FakeAuthStateNotifier(_authenticatedState(), _ReadOnlyRef(container))),
          ],
          child: const MaterialApp(
            home: StockCountFormPage(companyId: 'BAS', branchId: 'BAS1', stockcntId: 'SC002'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('This count has already been POSTED and can no longer be edited.'),
        findsOneWidget,
      );
      // No form controls or Save button are rendered while blocked.
      expect(find.text('Save draft'), findsNothing);
      expect(find.text('Scan'), findsNothing);
      expect(fakeRepo.updateCalls, isEmpty);
    });

    Future<_FakeStockCountRepository> scanOneAndReview(WidgetTester tester, {bool refuseApprove = false}) async {
      final fakeRepo = _FakeStockCountRepository({
        'SC_NEW': const StockCount(
          companyId: 'BAS', branchId: 'BAS1', stockcntId: 'SC_NEW', cntType: 'CNT', status: 'OPEN',
          stockcntDate: '2026-07-20', whseCode: 'BBPOS', totalItems: 1, totalCountQty: 1, totalVarQty: -2,
          dateUpdated: '2026-07-20', lines: [],
        ),
      })..refuseApprove = refuseApprove;
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            stockOnHandProvider.overrideWithValue(_onHand),
            stockCountRepositoryProvider.overrideWithValue(fakeRepo),
            productRepositoryProvider.overrideWithValue(_FakeProductRepository(_scannedProduct)),
            barcodeScannerServiceProvider.overrideWithValue(_FakeBarcodeScannerService('1234567890')),
            authStateProvider.overrideWith((ref) => _FakeAuthStateNotifier(_authenticatedState(), _ReadOnlyRef(container))),
            warehousesProvider('BAS').overrideWith((ref) async => _warehouses),
          ],
          child: const MaterialApp(home: StockCountFormPage(whseCode: 'BBPOS')),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Scan'));
      await tester.pumpAndSettle();
      expect(find.text('Short 2'), findsOneWidget);
      await tester.tap(find.text('Review 1'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Update stock'));
      await tester.pumpAndSettle();
      return fakeRepo;
    }

    testWidgets('submitting sends the variance, then approves and updates stock', (tester) async {
      final repo = await scanOneAndReview(tester);

      final line = (repo.createCalls.single['lines']! as List<StockCountLine>).single;
      expect(line.compQty, 3);
      expect(line.variance, -2);
      expect(repo.actions, ['approve SC_NEW', 'post SC_NEW']);
    });

    testWidgets('a refused approval keeps the draft and a retry does not create a second count', (tester) async {
      final repo = await scanOneAndReview(tester, refuseApprove: true);

      expect(find.textContaining('Saved as SC_NEW, not approved'), findsOneWidget);
      expect(repo.actions, isEmpty);
      await tester.tap(find.text('Save draft'));
      await tester.pumpAndSettle();
      expect(repo.createCalls, hasLength(1));
      expect(repo.updateCalls, hasLength(1));
    });

    testWidgets('scanning the same product twice merges into one line instead of duplicating it', (tester) async {
      final fakeRepo = _FakeStockCountRepository({});
      final fakeProductRepo = _FakeProductRepository(_scannedProduct);
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            stockOnHandProvider.overrideWithValue(_onHand),
            stockCountRepositoryProvider.overrideWithValue(fakeRepo),
            productRepositoryProvider.overrideWithValue(fakeProductRepo),
            barcodeScannerServiceProvider.overrideWithValue(_FakeBarcodeScannerService('1234567890')),
            authStateProvider.overrideWith((ref) => _FakeAuthStateNotifier(_authenticatedState(), _ReadOnlyRef(container))),
            warehousesProvider('BAS').overrideWith((ref) async => _warehouses),
          ],
          child: const MaterialApp(home: StockCountFormPage(whseCode: 'BBPOS')),
        ),
      );
      await tester.pumpAndSettle();

      // First scan adds a new line with qty 1.
      await tester.tap(find.text('Scan'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_inCard('Scanned Product'), findsOneWidget);
      expect(_inCard('1'), findsOneWidget);

      // Second scan of the same barcode/product must merge into the existing
      // line (qty -> 2) rather than adding a second ListTile with the same
      // ValueKey (productTypeCode_productCode), which would otherwise throw
      // a duplicate GlobalKey/duplicate-key FlutterError during reconciliation.
      await tester.tap(find.text('Scan'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_inCard('Scanned Product'), findsOneWidget);
      expect(_inCard('2'), findsOneWidget);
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
      final fakeRepo = _FakeStockCountRepository({});
      final fakeProductRepo = _FakeProductRepository(_scannedProduct);
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            stockOnHandProvider.overrideWithValue(_onHand),
            stockCountRepositoryProvider.overrideWithValue(fakeRepo),
            productRepositoryProvider.overrideWithValue(fakeProductRepo),
            authStateProvider.overrideWith((ref) => _FakeAuthStateNotifier(_authenticatedState(), _ReadOnlyRef(container))),
            warehousesProvider('BAS').overrideWith((ref) async => _warehouses),
          ],
          child: const MaterialApp(home: StockCountFormPage(whseCode: 'BBPOS')),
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

      // Tap the same result again — merges into the same line (qty -> 2)
      // instead of duplicating it, exercising the shared _addOrMergeProduct
      // path from the picker side rather than the scan side.
      await tester.tap(find.text('Scanned Product').first);
      await tester.pump();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Done · 2 added'));
      await tester.pumpAndSettle();

      expect(_inCard('Scanned Product'), findsOneWidget);
      expect(_inCard('2'), findsOneWidget);
    });

    testWidgets('a removed item can be undone, and is left out of the saved count', (tester) async {
      final repo = await _pumpEdit(tester);
      expect(_total('total_items', '2'), findsOneWidget);
      expect(_total('total_counted', '8'), findsOneWidget);
      expect(_total('total_variance', '+2'), findsOneWidget);

      await tester.drag(find.text('Existing Product'), const Offset(-600, 0));
      await tester.pumpAndSettle();
      expect(_titles(tester), ['Second Product']);
      expect(_total('total_counted', '5'), findsOneWidget);

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(_titles(tester), ['Second Product', 'Existing Product']);

      await tester.drag(find.text('Existing Product'), const Offset(-600, 0));
      await tester.pumpAndSettle(const Duration(seconds: 5));
      await tester.tap(find.text('Save draft'));
      await tester.pumpAndSettle();
      final saved = repo.updateCalls.single['lines']! as List<StockCountLine>;
      expect(saved.map((line) => line.productCode), ['P009']);
    });

    testWidgets('the search works with the variance filter, and a scan clears both', (tester) async {
      await _pumpEdit(tester);
      await tester.enterText(find.byKey(const Key('filter_items')), '9780');
      await tester.pumpAndSettle();
      expect(_titles(tester), ['Second Product']);
      expect(find.text('1 of 2 items'), findsOneWidget);

      await tester.ensureVisible(find.text('Match 1'));
      await tester.tap(find.text('Match 1'));
      await tester.pumpAndSettle();
      expect(find.text('No added item matches "9780"'), findsOneWidget);

      await tester.tap(find.text('Scan'));
      await tester.pumpAndSettle();
      expect(_titles(tester), ['Scanned Product', 'Second Product', 'Existing Product']);
      final cards = tester.widgetList<StockCountLineCard>(find.byType(StockCountLineCard));
      expect(cards.map((card) => card.isLatest), [true, false, false]);
    });
  });
}

const _secondLine = StockCountLine(
  productCode: 'P009',
  productTypeCode: 'BOOK',
  productTitle: 'Second Product',
  priceWithGst: 20,
  cost: 5,
  countQty: 5,
  barcode: '9780001',
);

/// The form on a phone, editing a count that holds two items.
Future<_FakeStockCountRepository> _pumpEdit(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repo = _FakeStockCountRepository({
    'SC001': const StockCount(
      companyId: 'BAS',
      branchId: 'BAS1',
      stockcntId: 'SC001',
      cntType: 'CNT',
      status: 'OPEN',
      stockcntDate: '2020-08-02',
      whseCode: 'BBPOS',
      totalItems: 2,
      totalCountQty: 8,
      totalVarQty: 0,
      dateUpdated: '2020-08-02',
      lines: [_existingLine, _secondLine],
    ),
  });
  final container = ProviderContainer();
  addTearDown(container.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        stockOnHandProvider.overrideWithValue(_onHand),
        stockCountRepositoryProvider.overrideWithValue(repo),
        productRepositoryProvider.overrideWithValue(_FakeProductRepository(_scannedProduct)),
        barcodeScannerServiceProvider.overrideWithValue(_FakeBarcodeScannerService('1234567890')),
        authStateProvider.overrideWith((ref) => _FakeAuthStateNotifier(_authenticatedState(), _ReadOnlyRef(container))),
        warehousesProvider('BAS').overrideWith((ref) async => _warehouses),
      ],
      child: const MaterialApp(
        home: StockCountFormPage(companyId: 'BAS', branchId: 'BAS1', stockcntId: 'SC001'),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

List<String> _titles(WidgetTester tester) => tester
    .widgetList<StockCountLineCard>(find.byType(StockCountLineCard))
    .map((card) => card.line.productTitle)
    .toList();

Finder _inCard(String text) => find.descendant(of: find.byType(StockCountLineCard), matching: find.text(text));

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
      features: const ['STOCK_COUNT'],
      accessToken: 'a',
      refreshToken: 'r',
      accessTokenExpiresAt: DateTime.now().add(const Duration(minutes: 10)),
    ),
  );
}

/// Test-only [AuthStateNotifier] that pins [state] to a fixed value and never
/// performs the real, I/O-bound session restoration. Mirrors the pattern in
/// `test/features/stock_count/presentation/stock_count_list_page_test.dart`.
class _FakeAuthStateNotifier extends AuthStateNotifier {
  _FakeAuthStateNotifier(AuthState initial, Ref ref) : super(ref) {
    state = initial;
  }

  @override
  Future<void> restoreSession() async {
    // No-op: prevents the real (unmocked) SecureTokenStorage read that the
    // base constructor would otherwise trigger.
  }
}

/// Minimal [Ref] stub that forwards only [read] to a real [ProviderContainer]
/// and fails loudly for anything else, rather than silently returning null
/// for unhandled members (as a `noSuchMethod`-catch-all stub would).
class _ReadOnlyRef implements Ref {
  _ReadOnlyRef(this._container);

  final ProviderContainer _container;

  @override
  T read<T>(ProviderListenable<T> provider) => _container.read(provider);

  @override
  dynamic noSuchMethod(Invocation invocation) {
    throw UnsupportedError(
      'Unexpected Ref member invoked on test stub: ${invocation.memberName}. '
      'Only read() is supported.',
    );
  }
}
