// test/features/stock_pick/presentation/pages/stock_pick_list_page_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dtsretail_app/features/authentication/domain/entities/auth_session.dart';
import 'package:dtsretail_app/features/authentication/presentation/providers/auth_providers.dart';
import 'package:dtsretail_app/features/stock_pick/domain/entities/stock_pick.dart';
import 'package:dtsretail_app/features/stock_pick/domain/entities/stock_pick_line.dart';
import 'package:dtsretail_app/features/stock_pick/domain/repository/stock_pick_repository.dart';
import 'package:dtsretail_app/features/stock_pick/presentation/pages/stock_pick_list_page.dart';
import 'package:dtsretail_app/features/stock_pick/presentation/providers/stock_pick_providers.dart';
import 'package:dtsretail_app/shared/warehouse/warehouse.dart';
import 'package:dtsretail_app/shared/warehouse/warehouse_providers.dart';

const _warehouses = [
  Warehouse(code: 'BBPOS', description: 'Main Warehouse', branchCode: 'BAS1'),
  Warehouse(code: 'BBPOS2', description: 'Overflow Warehouse', branchCode: 'BAS2'),
];

class _FakeStockPickRepository implements StockPickRepository {
  _FakeStockPickRepository({this.items = const []});

  final List<StockPick> items;
  String? lastStatus;
  String? lastWarehouse;
  int searchCallCount = 0;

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
    searchCallCount++;
    lastStatus = status;
    lastWarehouse = warehouse;
    return StockPickSearchResult(
      items: items.skip(page * size).take(size).toList(),
      totalElements: items.length,
      totalPages: (items.length / size).ceil(),
    );
  }

  @override
  Future<StockPick> getDetail({required String companyId, required String branchId, required String stockPickId}) {
    throw UnimplementedError();
  }

  @override
  Future<StockPick> create({
    required String companyId,
    required String branchId,
    required String whseCode,
    required List<StockPickLine> lines,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<StockPick> update({
    required String companyId,
    required String branchId,
    required String stockPickId,
    required String whseCode,
    required List<StockPickLine> lines,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<void> delete({required String companyId, required String branchId, required String stockPickId}) {
    throw UnimplementedError();
  }
}

final _samplePick = _pick('IP0001');

StockPick _pick(String id) => StockPick(
  companyId: 'BAS',
  branchId: 'BAS1',
  stockPickId: id,
  status: 'OPEN',
  whseCode: 'BBPOS',
  stockPickDate: '2026-07-24',
  totalItems: 1,
  totalQty: 10,
  totalNettPrice: 299,
  totalNettCost: 130.8,
  dateUpdated: '2026-07-24T10:00:00',
  lines: const [],
);

void main() {
  testWidgets('shows stock pick results for the authenticated session', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          stockPickRepositoryProvider.overrideWithValue(_FakeStockPickRepository(items: [_samplePick])),
          warehousesProvider('BAS').overrideWith((ref) async => _warehouses),
          authStateProvider.overrideWith((ref) => _FakeAuthStateNotifier(_authenticatedState(), _ReadOnlyRef(container))),
        ],
        child: const MaterialApp(home: StockPickListPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('IP0001'), findsOneWidget);
  });

  testWidgets('shows an empty state with a working Create Stock Pick button', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          stockPickRepositoryProvider.overrideWithValue(_FakeStockPickRepository()),
          warehousesProvider('BAS').overrideWith((ref) async => _warehouses),
          authStateProvider.overrideWith((ref) => _FakeAuthStateNotifier(_authenticatedState(), _ReadOnlyRef(container))),
        ],
        child: const MaterialApp(home: StockPickListPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No stock picks found.'), findsOneWidget);
    expect(find.text('Create Stock Pick'), findsOneWidget);

    await tester.tap(find.text('Create Stock Pick'));
    await tester.pumpAndSettle();

    expect(find.text('Select Warehouse'), findsOneWidget);
  });

  testWidgets('changing the status filter re-queries with the selected status', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final repo = _FakeStockPickRepository(items: [_samplePick]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          stockPickRepositoryProvider.overrideWithValue(repo),
          warehousesProvider('BAS').overrideWith((ref) async => _warehouses),
          authStateProvider.overrideWith((ref) => _FakeAuthStateNotifier(_authenticatedState(), _ReadOnlyRef(container))),
        ],
        child: const MaterialApp(home: StockPickListPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(repo.lastStatus, isNull);

    await tester.tap(find.text('Open').first);
    await tester.pumpAndSettle();

    expect(repo.lastStatus, 'OPEN');
  });

  testWidgets('changing the warehouse filter re-queries with the selected warehouse', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final repo = _FakeStockPickRepository(items: [_samplePick]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          stockPickRepositoryProvider.overrideWithValue(repo),
          warehousesProvider('BAS').overrideWith((ref) async => _warehouses),
          authStateProvider.overrideWith((ref) => _FakeAuthStateNotifier(_authenticatedState(), _ReadOnlyRef(container))),
        ],
        child: const MaterialApp(home: StockPickListPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(repo.lastWarehouse, isNull);

    await tester.tap(find.byKey(const Key('warehouse_switcher')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('BBPOS2'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use warehouse'));
    await tester.pumpAndSettle();

    expect(repo.lastWarehouse, 'BBPOS2');
  });

  testWidgets('keeps the server order and loads older picks on scrolling down', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final repo = _FakeStockPickRepository(items: [for (var i = 45; i > 0; i--) _pick('IP${1000 + i}')]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          stockPickRepositoryProvider.overrideWithValue(repo),
          warehousesProvider('BAS').overrideWith((ref) async => _warehouses),
          authStateProvider.overrideWith((ref) => _FakeAuthStateNotifier(_authenticatedState(), _ReadOnlyRef(container))),
        ],
        child: const MaterialApp(home: StockPickListPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('IP1045'), findsOneWidget);
    final callsAtFirst = repo.searchCallCount;

    await tester.scrollUntilVisible(find.text('IP1001'), 400, scrollable: find.byType(Scrollable).last, maxScrolls: 60);
    expect(repo.searchCallCount - callsAtFirst, 2);
    await tester.pumpAndSettle();
    expect(find.text('Show more'), findsNothing);
  });

  testWidgets('pull-to-refresh re-queries', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final repo = _FakeStockPickRepository(items: [_samplePick]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          stockPickRepositoryProvider.overrideWithValue(repo),
          warehousesProvider('BAS').overrideWith((ref) async => _warehouses),
          authStateProvider.overrideWith((ref) => _FakeAuthStateNotifier(_authenticatedState(), _ReadOnlyRef(container))),
        ],
        child: const MaterialApp(home: StockPickListPage()),
      ),
    );
    await tester.pumpAndSettle();
    final callsBeforeRefresh = repo.searchCallCount;

    await tester.fling(find.byType(CustomScrollView), const Offset(0, 300), 1000);
    await tester.pumpAndSettle();

    expect(repo.searchCallCount, greaterThan(callsBeforeRefresh));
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
