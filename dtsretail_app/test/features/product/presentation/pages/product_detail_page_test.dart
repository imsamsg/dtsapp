import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/core/api/api_exception.dart';
import 'package:dtsretail_app/features/authentication/domain/entities/auth_session.dart';
import 'package:dtsretail_app/features/authentication/presentation/providers/auth_providers.dart';
import 'package:dtsretail_app/features/product/data/datasource/remote/product_insights_remote_datasource.dart';
import 'package:dtsretail_app/features/product/domain/entities/product.dart';
import 'package:dtsretail_app/features/product/domain/entities/product_insights.dart';
import 'package:dtsretail_app/features/product/domain/repository/product_repository.dart';
import 'package:dtsretail_app/features/product/presentation/pages/product_detail_page.dart';
import 'package:dtsretail_app/features/product/presentation/providers/product_insights_providers.dart';
import 'package:dtsretail_app/features/product/presentation/providers/product_providers.dart';
import 'package:dtsretail_app/features/product/presentation/widgets/product_summary.dart';
import 'package:dtsretail_app/shared/warehouse/current_warehouse.dart';
import 'package:dtsretail_app/shared/warehouse/warehouse_providers.dart';

const _product = Product(
  companyId: 'BAS',
  productTypeCode: 'BOOK',
  productCode: '2007786553',
  productBarcode: '2007786553',
  productTitle: 'Test Product',
  productBrand: 'NATIO',
  isEnabled: true,
  isDiscontinued: false,
  priceWithGst: 29.9,
  priceWithoutGst: 27.94,
  cost: 13.08,
  uom: 'CPY',
  qtyOnHand: 10,
);

class _FakeProductRepository implements ProductRepository {
  _FakeProductRepository({this.error});
  final ApiException? error;

  @override
  Future<ProductSearchResult> search({
    required String companyId,
    String? searchString,
    int searchKey = 0,
    int page = 0,
    int size = 20,
    String sortBy = 'productCode',
    String sortDirection = 'asc',
  }) {
    throw UnimplementedError();
  }

  @override
  Future<Product> getDetail({required String companyId, required String productTypeCode, required String productCode}) async {
    if (error != null) throw error!;
    return _product;
  }
}

/// Grows the test surface so the hero image and every info-card row render
/// on screen at once. The default 800x600 test viewport is shorter than the
/// hero image alone (768x640 at aspectRatio 1.2), which pushes the rest of
/// the page below the fold; `SliverMultiBoxAdaptorElement.debugVisitOnstageChildren`
/// then treats those rows as offstage, so `find.text()` (skipOffstage: true
/// by default) reports them as not found even though they're built and
/// laid out. Mirrors `_growSurface` in `dashboard_page_test.dart`.
Future<void> _growSurface(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(800, 1800));
  addTearDown(() => tester.binding.setSurfaceSize(null));
}

class _FakeInsights implements ProductInsightsRemoteDatasource {
  _FakeInsights({this.canSeeCost = true});
  final bool canSeeCost;
  final movementWarehouses = <String?>[];

  @override
  Future<bool> canViewCost() async => canSeeCost;

  @override
  Future<double?> gstRate(String companyId) async => 9;

  @override
  Future<StockOverview> stock({
    required String companyId,
    required String productTypeCode,
    required String productCode,
  }) async => const StockOverview(
    totalOnHand: 15,
    warehouses: [
      WarehouseStock(code: 'BB', description: 'Bras Basah', onHand: 24),
      WarehouseStock(code: 'BBPOS', description: 'Bras Basah POS', onHand: -9),
      WarehouseStock(code: 'KL', description: 'Kuala Lumpur', onHand: 0),
    ],
  );

  @override
  Future<List<SupplierPrice>> suppliers({
    required String companyId,
    required String productTypeCode,
    required String productCode,
  }) async => const [
    SupplierPrice(
      code: 'ING', name: 'INGRAM', isDefault: true, currency: 'USD', price: 20, nett: 18, discount: '10%', rate: 1.3,
    ),
    SupplierPrice(code: 'ARR', name: 'ALL RIGHTS', isDefault: false, currency: 'HKD', price: 16, nett: 16, discount: ''),
  ];

  @override
  Future<List<StockMovement>> movements({
    required String companyId,
    required String productTypeCode,
    required String productCode,
    String? warehouseCode,
    int limit = 15,
  }) async {
    movementWarehouses.add(warehouseCode);
    return [
      StockMovement(
        type: 'POS', date: DateTime(2026, 12, 25), documentNo: 'PS2026120040', warehouseCode: 'BBPOS', quantity: 1,
        isOut: true, nett: 50, cost: 27.33,
      ),
    ];
  }

  @override
  Future<String?> codeDescription({required String companyId, required String table, required String code}) async =>
      null;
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

void main() {
  Widget buildPage(ProductRepository repo, {_FakeInsights? insights, String? warehouse}) {
    return ProviderScope(
      overrides: [
        productRepositoryProvider.overrideWithValue(repo),
        productInsightsDatasourceProvider.overrideWithValue(insights ?? _FakeInsights()),
        authStateProvider.overrideWith((ref) => _Auth()),
        warehousesProvider.overrideWith((ref, companyId) async => const []),
        currentWarehouseProvider.overrideWith((ref) => warehouse),
      ],
      child: const MaterialApp(
        home: ProductDetailPage(companyId: 'BAS', productTypeCode: 'BOOK', productCode: '2007786553'),
      ),
    );
  }

  testWidgets('shows a placeholder while fetching', (tester) async {
    await tester.pumpWidget(buildPage(_FakeProductRepository()));
    expect(find.byType(ProductSummarySkeleton), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('shows product details once loaded', (tester) async {
    await _growSurface(tester);
    await tester.pumpWidget(buildPage(_FakeProductRepository()));
    await tester.pumpAndSettle();

    expect(find.text('Test Product'), findsOneWidget);
    expect(find.text('BOOK · NATIO'), findsOneWidget);
    expect(find.text('CPY'), findsOneWidget);
    expect(find.text('\$29.90'), findsOneWidget);
    expect(find.text('\$13.08'), findsOneWidget);
    expect(find.text('Physical info'), findsOneWidget);
  });

  testWidgets('locks every cost without the permission', (tester) async {
    await _growSurface(tester);
    await tester.pumpWidget(buildPage(_FakeProductRepository(), insights: _FakeInsights(canSeeCost: false)));
    await tester.pumpAndSettle();

    expect(find.text('\$29.90'), findsOneWidget);
    expect(find.text('\$13.08'), findsNothing);
    expect(find.text('Locked'), findsOneWidget);

    await tester.tap(find.text('Suppliers'));
    await tester.pumpAndSettle();
    expect(find.text('INGRAM'), findsOneWidget);
    expect(find.textContaining('26.00'), findsNothing);
    expect(find.textContaining('USD'), findsNothing);

    await tester.tap(find.text('Recent'));
    await tester.pumpAndSettle();
    expect(find.text('\$50.00'), findsOneWidget);
    expect(find.text('\$27.33'), findsNothing);
  });

  testWidgets('shows the total for all warehouses, then the chosen warehouse', (tester) async {
    await _growSurface(tester);
    final insights = _FakeInsights();
    await tester.pumpWidget(buildPage(_FakeProductRepository(), insights: insights));
    await tester.pumpAndSettle();
    expect(find.text('ALL · 15'), findsOneWidget);
    expect(find.text('In Stock'), findsOneWidget);

    await tester.tap(find.text('Stock'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('BBPOS'));
    await tester.pumpAndSettle();
    expect(find.text('BBPOS · -9'), findsOneWidget);
    expect(find.text('Out of Stock'), findsOneWidget);
    expect(find.text('ACTIVE'), findsOneWidget);

    await tester.tap(find.text('Recent'));
    await tester.pumpAndSettle();
    expect(insights.movementWarehouses, ['BBPOS']);

    await tester.tap(find.text('Stock'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('BBPOS').last);
    await tester.pumpAndSettle();
    expect(find.text('ALL · 15'), findsOneWidget);
  });

  testWidgets('filters warehouses to those needing attention', (tester) async {
    await _growSurface(tester);
    await tester.pumpWidget(buildPage(_FakeProductRepository()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stock'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Alert (1)'));
    await tester.pumpAndSettle();

    expect(find.text('BBPOS'), findsOneWidget);
    expect(find.text('KL'), findsNothing);
  });

  testWidgets('switches supplier prices between local and supplier currency', (tester) async {
    await _growSurface(tester);
    await tester.pumpWidget(buildPage(_FakeProductRepository()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Suppliers'));
    await tester.pumpAndSettle();

    expect(find.text('\$26.00'), findsOneWidget);
    expect(find.text('USD 20.00 @ 1.3000'), findsOneWidget);
    // No rate for this one, so it keeps its own currency.
    expect(find.text('HKD 16.00'), findsNWidgets(2));
    expect(find.text('No exchange rate'), findsOneWidget);

    await tester.tap(find.text('FC'));
    await tester.pumpAndSettle();
    expect(find.text('USD 20.00'), findsOneWidget);
  });

  testWidgets('shows an error view on failure', (tester) async {
    await tester.pumpWidget(
      buildPage(_FakeProductRepository(error: const NetworkException('Unable to reach the server. Check your connection.'))),
    );
    await tester.pumpAndSettle();

    expect(find.text('Unable to reach the server. Check your connection.'), findsOneWidget);
  });

  testWidgets('never shows an edit icon (read-only per foundation spec)', (tester) async {
    await _growSurface(tester);
    await tester.pumpWidget(buildPage(_FakeProductRepository()));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.edit), findsNothing);
  });
}
