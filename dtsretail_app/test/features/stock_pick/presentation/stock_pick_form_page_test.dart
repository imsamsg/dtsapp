// test/features/stock_pick/presentation/stock_pick_form_page_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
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
import 'package:dtsretail_app/features/stock_pick/presentation/providers/stock_pick_providers.dart';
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

  @override
  Future<StockPickSearchResult> search({
    required String companyId,
    required String branchId,
    String? status,
    String? warehouse,
    int page = 0,
    int size = 20,
  }) async {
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

/// Stands in for the list and detail screens underneath the form: both keep
/// watching their providers while the form is open on top.
class _ScreenBehindForm extends ConsumerWidget {
  const _ScreenBehindForm({required this.form, this.watchDetail = false});

  final Widget form;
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
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => form)),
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
          child: const MaterialApp(
            home: _ScreenBehindForm(
              watchDetail: true,
              form: StockPickFormPage(companyId: 'BAS', branchId: 'BAS1', stockPickId: 'IP001'),
            ),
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
      await tester.tap(find.text('Save'));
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
          child: const MaterialApp(home: _ScreenBehindForm(form: StockPickFormPage(whseCode: 'BBPOS'))),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open form'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Scan barcode'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(find.text('list: IP_NEW=1.0'), findsOneWidget);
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
      expect(find.text('Save'), findsNothing);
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

      expect(find.text('New Stock Pick'), findsOneWidget);
      expect(find.textContaining('BBPOS · Main Warehouse'), findsOneWidget);

      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(find.text('Add at least one line to save this pick.'), findsOneWidget);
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
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const StockPickFormPage(companyId: 'BAS', branchId: 'BAS1', stockPickId: 'IP001'),
                      ),
                    ),
                    child: const Text('Open Form'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Form'));
      await tester.pumpAndSettle();

      expect(find.text('Existing Product'), findsOneWidget);
      expect(find.text('Edit Stock Pick'), findsOneWidget);
      expect(find.textContaining('BBPOS · Main Warehouse'), findsOneWidget);

      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(fakeRepo.updateCalls, hasLength(1));
      expect(fakeRepo.updateCalls.single['stockPickId'], 'IP001');
      expect(fakeRepo.updateCalls.single['whseCode'], 'BBPOS');
      expect(find.text('Open Form'), findsOneWidget);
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
      expect(find.text('Save'), findsNothing);
      expect(find.text('Scan barcode'), findsNothing);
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

      await tester.tap(find.text('Scan barcode'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Scanned Product'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);

      await tester.tap(find.text('Scan barcode'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Scanned Product'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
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

      await tester.tap(find.text('Search product'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'anything');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Scanned Product').first);
      await tester.pump();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Scanned Product').first);
      await tester.pump();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Back'));
      await tester.pumpAndSettle();

      expect(find.text('Scanned Product'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
    });
  });
}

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
