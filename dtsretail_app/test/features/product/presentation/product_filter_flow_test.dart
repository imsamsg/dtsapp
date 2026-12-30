import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dtsretail_app/features/authentication/domain/entities/auth_session.dart';
import 'package:dtsretail_app/features/authentication/presentation/providers/auth_providers.dart';
import 'package:dtsretail_app/features/product/data/datasource/remote/product_filter_remote_datasource.dart';
import 'package:dtsretail_app/features/product/domain/entities/product.dart';
import 'package:dtsretail_app/features/product/domain/entities/product_filter.dart';
import 'package:dtsretail_app/features/product/presentation/pages/product_filter_page.dart';
import 'package:dtsretail_app/features/product/presentation/pages/product_list_page.dart';
import 'package:dtsretail_app/features/product/presentation/providers/product_filter_providers.dart';

class _FakeFilterDatasource extends ProductFilterRemoteDatasource {
  _FakeFilterDatasource({this.isEmpty = false}) : super(Dio());

  final bool isEmpty;
  final searches = <ProductFilter>[];

  @override
  Future<ProductSearchResult> search({
    required String companyId,
    required ProductFilter filter,
    String keyword = '',
    String? productType,
    bool? inStock,
    int page = 0,
    int size = 20,
    String sortBy = 'productCode',
    String sortDirection = 'asc',
  }) async {
    searches.add(filter);
    if (isEmpty) return const ProductSearchResult(items: [], totalElements: 0, totalPages: 0);
    return const ProductSearchResult(items: [_atlas], totalElements: 1, totalPages: 1);
  }

  @override
  Future<List<ProductFilterOption>> options({
    required String companyId,
    required ProductFilterField field,
    String text = '',
  }) async {
    if (field == ProductFilterField.productType) {
      return const [ProductFilterOption(code: 'BOOK', description: 'Book')];
    }
    return const [ProductFilterOption(code: 'REF', description: 'Reference')];
  }
}

const _atlas = Product(
  companyId: 'BAS',
  productTypeCode: 'BOOK',
  productCode: 'B1',
  productBarcode: '1',
  productTitle: 'World atlas',
  productBrand: 'Meridian',
  isEnabled: true,
  isDiscontinued: false,
  priceWithGst: 42.9,
  priceWithoutGst: 39.36,
  cost: 24,
  uom: 'EA',
  qtyOnHand: 18,
);

Future<void> _open(WidgetTester tester, _FakeFilterDatasource datasource) async {
  // Narrow phone, so overflow shows up here.
  await tester.binding.setSurfaceSize(const Size(360, 760));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final container = ProviderContainer();
  addTearDown(container.dispose);
  final router = GoRouter(
    initialLocation: '/products',
    routes: [
      GoRoute(
        path: '/products',
        builder: (_, __) => const ProductListPage(),
        routes: [
          GoRoute(
            path: 'filter',
            builder: (_, state) => ProductFilterPage(initial: state.extra! as ProductFilter),
          ),
        ],
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        productFilterDatasourceProvider.overrideWithValue(datasource),
        authStateProvider.overrideWith((ref) => _FakeAuthStateNotifier(_ReadOnlyRef(container))),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Filters'));
  await tester.pumpAndSettle();
  expect(find.text('Filter products'), findsOneWidget);
  // A panel from the right over 70% of the screen, the list still beside it.
  final panel = tester.getRect(find.byKey(const Key('filter_panel')));
  final screen = tester.getRect(find.byType(MaterialApp));
  expect(panel.right, screen.right);
  expect(panel.width, moreOrLessEquals(screen.width * .7, epsilon: 1));
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('Type is search-only and survives clearing advanced filters', (tester) async {
    final source = _FakeFilterDatasource();
    await _open(tester, source);
    expect(find.widgetWithText(InputDecorator, 'Type'), findsNothing);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('search-type')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Book').first);
    await tester.pumpAndSettle();
    expect(find.text('1 found'), findsOneWidget);
    expect(find.byType(InputChip), findsNothing);
    await tester.tap(find.byKey(const Key('search-stock')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('In Stock').last);
    await tester.pumpAndSettle();
    expect(find.byType(InputChip), findsNothing);
    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Title'), 'atlas');
    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();
    expect(find.text('1 filtered'), findsOneWidget);
    await tester.tap(find.byTooltip('Remove filter'));
    await tester.pumpAndSettle();
    expect(find.text('1 found'), findsOneWidget);
    expect(find.text('Book'), findsWidgets);
    expect(find.text('In Stock'), findsWidgets);
    expect(find.byType(InputChip), findsNothing);
  });

  testWidgets('filters by typed and picked fields, then removes them one at a time', (tester) async {
    final datasource = _FakeFilterDatasource();
    await _open(tester, datasource);

    await tester.tap(find.text('Exact'));
    await tester.enterText(find.widgetWithText(TextField, 'SKU / code'), ' B1 ');
    await tester.tap(find.widgetWithText(InputDecorator, 'Category'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reference'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();

    const reference = {ProductFilterField.category: ProductFilterOption(code: 'REF')};
    expect(
      datasource.searches.single,
      const ProductFilter(matchMode: ProductMatchMode.exact, code: 'B1', options: reference),
    );
    expect(find.text('World atlas'), findsOneWidget);
    expect(find.text('1 filtered'), findsOneWidget);
    expect(find.text('Category: Reference'), findsOneWidget);

    await tester.tap(find.byTooltip('Remove filter').first);
    await tester.pumpAndSettle();
    expect(datasource.searches.last, const ProductFilter(matchMode: ProductMatchMode.exact, options: reference));

    await tester.tap(find.byTooltip('Remove filter'));
    await tester.pumpAndSettle();
    expect(find.text('World atlas'), findsNothing);
    expect(datasource.searches, hasLength(2));
  });

  testWidgets('reopening keeps the filter, and going back does not change it', (tester) async {
    final datasource = _FakeFilterDatasource();
    await _open(tester, datasource);
    await tester.enterText(find.widgetWithText(TextField, 'Title'), 'atlas');
    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'atlas'), findsOneWidget);
    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'atlas'), findsNothing);

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('World atlas'), findsOneWidget);
    expect(datasource.searches, hasLength(1));
  });

  testWidgets('tapping beside the panel closes it without searching', (tester) async {
    final datasource = _FakeFilterDatasource();
    await _open(tester, datasource);
    await tester.tapAt(const Offset(20, 300));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('filter_panel')), findsNothing);
    expect(datasource.searches, isEmpty);
  });

  testWidgets('does not search when the lowest price is above the highest', (tester) async {
    final datasource = _FakeFilterDatasource();
    await _open(tester, datasource);
    await tester.scrollUntilVisible(find.text('Nett price only'), 200, scrollable: find.byType(Scrollable).first);
    await tester.enterText(find.widgetWithText(TextField, 'Lowest price'), '30');
    await tester.enterText(find.widgetWithText(TextField, 'Highest price'), '10');
    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();

    expect(find.text('The lowest price is above the highest price'), findsOneWidget);
    expect(datasource.searches, isEmpty);
  });

  testWidgets('offers to change the filter when nothing matches', (tester) async {
    await _open(tester, _FakeFilterDatasource(isEmpty: true));
    await tester.enterText(find.widgetWithText(TextField, 'Title'), 'zzz');
    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();
    expect(find.text('No products found'), findsOneWidget);
    expect(find.text('Change filters'), findsOneWidget);
  });
}

class _FakeAuthStateNotifier extends AuthStateNotifier {
  _FakeAuthStateNotifier(super.ref) {
    state = AuthAuthenticated(
      AuthSession(
        loginId: 'demo',
        firstName: 'Demo',
        lastName: 'User',
        fullName: 'Demo User',
        companyId: 'BAS',
        branchId: 'BAS1',
        roleName: 'STAFF',
        features: const [],
        accessToken: 'a',
        refreshToken: 'r',
        accessTokenExpiresAt: DateTime.now().add(const Duration(minutes: 10)),
      ),
    );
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
  dynamic noSuchMethod(Invocation invocation) => throw UnsupportedError('${invocation.memberName}');
}
