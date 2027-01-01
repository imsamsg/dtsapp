import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dtsretail_app/shared/warehouse/warehouse.dart';
import 'package:dtsretail_app/shared/warehouse/warehouse_providers.dart';
import 'package:dtsretail_app/core/widgets/scanned_items_panel.dart';
import 'package:dtsretail_app/core/services/barcode_scanner_service.dart';
import 'package:dtsretail_app/features/authentication/domain/entities/auth_session.dart';
import 'package:dtsretail_app/features/authentication/presentation/providers/auth_providers.dart';
import 'package:dtsretail_app/features/dashboard/presentation/pages/dashboard_page.dart';
import 'package:dtsretail_app/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:dtsretail_app/features/pos_shift/domain/entities/pos_shift.dart';
import 'package:dtsretail_app/features/pos_shift/domain/entities/shift_bill.dart';
import 'package:dtsretail_app/features/pos_shift/domain/repository/pos_shift_repository.dart';
import 'package:dtsretail_app/features/pos_shift/presentation/providers/pos_shift_providers.dart';
import 'package:dtsretail_app/features/stock_count/domain/entities/stock_count.dart';
import 'package:dtsretail_app/features/stock_count/presentation/providers/stock_count_providers.dart';
import 'package:dtsretail_app/features/stock_pick/domain/entities/stock_pick.dart';
import 'package:dtsretail_app/features/stock_pick/presentation/providers/stock_pick_providers.dart';

/// Fake [BarcodeScannerService] that returns a fixed value instead of pushing
/// the real (untestable, camera-backed) scanner UI.
class _FakeBarcodeScannerService implements BarcodeScannerService {
  _FakeBarcodeScannerService(this.barcode);

  final String? barcode;

  @override
  Future<String?> scan(BuildContext context) async => barcode;

  @override
  Future<void> scanMany(
    BuildContext context, {
    required String title,
    required Future<ScanOutcome> Function(String code) onCode,
  }) async => onCode(barcode!);
}

class _FakePosShiftRepository implements PosShiftRepository {
  @override
  Future<List<ShiftBill>> getBills({
    required String companyId,
    required String branchId,
    required String terminalId,
    required String shiftNo,
  }) async => const [];

  @override
  Future<List<PosShift>> search({
    required String companyId,
    required String branchId,
    String? terminalId,
    DateTime? fromDate,
    DateTime? toDate,
  }) async => const [];
}

/// Phone-sized surface so the whole dashboard (KPIs, quick actions, session
/// card) is on screen; the default 800x600 clips the lower sections.
Future<void> _phoneSurface(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(414, 1500));
  addTearDown(() => tester.binding.setSurfaceSize(null));
}

class _FakeStockCountSearch extends StockCountSearchNotifier {
  @override
  Future<StockCountSearchResult> build(StockCountSearchQuery arg) async =>
      const StockCountSearchResult(items: [], totalElements: 7, totalPages: 1);
}

class _FakeStockPickSearch extends StockPickSearchNotifier {
  @override
  Future<StockPickSearchResult> build(StockPickSearchQuery arg) async =>
      const StockPickSearchResult(items: [], totalElements: 12, totalPages: 1);
}

List<Override> _overrides(
  ProviderContainer container, {
  BarcodeScannerService? scanner,
  Map<String, dynamic> Function(DashboardQuery query)? overview,
}) => [
  authStateProvider.overrideWith(
    (ref) => _FakeAuthStateNotifier(_authenticatedState(), _ReadOnlyRef(container)),
  ),
  stockCountSearchProvider.overrideWith(_FakeStockCountSearch.new),
  stockPickSearchProvider.overrideWith(_FakeStockPickSearch.new),
  posShiftRepositoryProvider.overrideWithValue(_FakePosShiftRepository()),
  warehousesProvider.overrideWith(
    (ref, companyId) async => const [Warehouse(code: 'BBPOS', description: 'Main', branchCode: 'BAS1')],
  ),
  dashboardOverviewProvider.overrideWith(
    (ref, query) async => overview?.call(query) ?? <String, dynamic>{
      'pos': {'gross': 1250.5, 'bills': 31, 'stockAlerts': [{'code': 'P9', 'title': 'Glue stick', 'qty': 2}]},
      'sales': {'gross': 200, 'previousGross': 100},
      'receiving': {'pendingUnits': 45, 'openPurchaseOrders': 9},
    },
  ),
  inventorySummaryProvider.overrideWith(
    (ref, branch) async => <String, dynamic>{'totalValue': 84200, 'productCount': 1942, 'lowStockProducts': 17},
  ),
  if (scanner != null) barcodeScannerServiceProvider.overrideWithValue(scanner),
];

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({'guided_tour_done_v1': true, 'bnext.voice.SAM.guide_v1': true}));

  testWidgets('shows the greeting, live KPIs, session info and quick actions', (tester) async {
    await _phoneSurface(tester);
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: _overrides(container),
        child: const MaterialApp(home: DashboardPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Sam'), findsOneWidget);

    // KPIs come from the count/pick searches (7 and 12 open).
    expect(find.text('Stock counts'), findsOneWidget);
    expect(find.text('7 open'), findsOneWidget);
    expect(find.text('Stock picks'), findsOneWidget);
    expect(find.text('12 open'), findsOneWidget);

    expect(find.text('1,250.50'), findsOneWidget);
    expect(find.text('31 bills'), findsOneWidget);
    expect(find.text('45 units · 9 POs'), findsOneWidget);
    expect(find.text('17 products'), findsOneWidget);
    // Not returned by the server, so a dash rather than a zero.
    expect(find.textContaining('—'), findsOneWidget);
    expect(find.text('Glue stick'), findsOneWidget);

    expect(find.text('New count'), findsOneWidget);
    expect(find.text('New pick'), findsOneWidget);
    expect(find.text('Receive'), findsNWidgets(2));
  });

  testWidgets('a new count or pick asks for the warehouse, then opens', (tester) async {
    await _phoneSurface(tester);
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final router = GoRouter(
      initialLocation: '/dashboard',
      routes: [
        GoRoute(path: '/dashboard', builder: (context, state) => const DashboardPage()),
        for (final kind in ['counts', 'picks'])
          GoRoute(
            path: '/stock-$kind/new',
            builder: (context, state) => Scaffold(body: Text('$kind in ${state.uri.queryParameters['whseCode']}')),
          ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(overrides: _overrides(container), child: MaterialApp.router(routerConfig: router)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('New count'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Main'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start count'));
    await tester.pumpAndSettle();
    expect(find.text('counts in BBPOS'), findsOneWidget);

    router.go('/dashboard');
    await tester.pumpAndSettle();

    await tester.tap(find.text('New pick'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Main'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start pick'));
    await tester.pumpAndSettle();
    expect(find.text('picks in BBPOS'), findsOneWidget);
  });

  testWidgets('scanning a barcode navigates to Products and forwards the scanned barcode', (tester) async {
    await _phoneSurface(tester);
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final router = GoRouter(
      initialLocation: '/dashboard',
      routes: [
        GoRoute(path: '/dashboard', builder: (context, state) => const DashboardPage()),
        GoRoute(
          path: '/products',
          builder: (context, state) => Scaffold(
            body: Text('Products Page: barcode=${state.uri.queryParameters['barcode']}'),
          ),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: _overrides(container, scanner: _FakeBarcodeScannerService('1234567890')),
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Scan barcode'));
    await tester.pumpAndSettle();

    // The scanned barcode must be forwarded as a query param so the product
    // list page can seed its search from it.
    expect(find.text('Products Page: barcode=1234567890'), findsOneWidget);
  });

  testWidgets('cancelling a barcode scan stays on the dashboard', (tester) async {
    await _phoneSurface(tester);
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: _overrides(container, scanner: _FakeBarcodeScannerService(null)),
        child: const MaterialApp(home: DashboardPage()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Scan barcode'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('New count'), findsOneWidget);
  });

  testWidgets('Last 7D and Last 30D ask for rolling days and show the dates counted', (tester) async {
    await _phoneSurface(tester);
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: _overrides(
          container,
          overview: (query) => <String, dynamic>{
            'period': query.period,
            'from': switch (query.period) { 'last30' => '2026-12-03', 'last7' => '2026-12-26', _ => '2027-01-01' },
            'to': '2027-01-01',
            'pos': {'gross': 0, 'bills': 0},
            'sales': {'gross': 0},
          },
        ),
        child: const MaterialApp(home: DashboardPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('0 bills'), findsOneWidget);

    await tester.tap(find.text('Last 30D'));
    await tester.pumpAndSettle();
    expect(find.text('0 bills · 3 Dec – 1 Jan'), findsOneWidget);

    await tester.tap(find.text('Last 7D'));
    await tester.pumpAndSettle();
    expect(find.text('0 bills · 26 Dec – 1 Jan'), findsOneWidget);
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
      features: const ['PRODUCT_VIEW', 'STOCK_COUNT'],
      accessToken: 'a',
      refreshToken: 'r',
      accessTokenExpiresAt: DateTime.now().add(const Duration(minutes: 10)),
    ),
  );
}

/// Test-only [AuthStateNotifier] that pins [state] to a fixed value and never
/// performs the real, I/O-bound session restoration.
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
/// and fails loudly for anything else.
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
