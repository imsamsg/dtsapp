import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dtsretail_app/features/authentication/domain/entities/auth_session.dart';
import 'package:dtsretail_app/features/authentication/presentation/providers/auth_providers.dart';
import 'package:dtsretail_app/features/product/domain/entities/product.dart';
import 'package:dtsretail_app/features/search/global_search_page.dart';
import 'package:dtsretail_app/features/stock_count/domain/entities/stock_count.dart';
import 'package:dtsretail_app/features/stock_pick/domain/entities/stock_pick.dart';
import 'package:dtsretail_app/shared/warehouse/warehouse.dart';
import 'package:dtsretail_app/shared/warehouse/warehouse_providers.dart';

const _product = Product(
  companyId: 'BAS',
  productTypeCode: 'BOOK',
  productCode: '2007786553',
  productBarcode: '2007786553',
  productTitle: 'Island Stories',
  productBrand: 'NATIO',
  isEnabled: true,
  isDiscontinued: false,
  priceWithGst: 29.9,
  priceWithoutGst: 27.94,
  cost: 13.08,
  uom: 'CPY',
  qtyOnHand: 10,
);

StockPick _pick(String id) => StockPick(
  companyId: 'BAS',
  branchId: 'BAS1',
  stockPickId: id,
  status: 'OPEN',
  whseCode: 'BBPOS',
  stockPickDate: '2026-12-24',
  totalItems: 1,
  totalQty: 10,
  totalNettPrice: 299,
  totalNettCost: 130.8,
  dateUpdated: '2026-12-24T10:00:00',
  lines: const [],
);

Widget _app(ProviderContainer container, {List<String>? asked}) => ProviderScope(
  overrides: [
    warehousesProvider(
      'BAS',
    ).overrideWith((ref) async => const [Warehouse(code: 'BBPOS', description: 'Main', branchCode: 'BAS1')]),
    authStateProvider.overrideWith((ref) => _FakeAuthStateNotifier(_authenticatedState(), _ReadOnlyRef(container))),
    globalProductSearchProvider.overrideWith((ref, q) async {
      asked?.add('product:${q.text}');
      return const ProductSearchResult(items: [_product], totalElements: 1, totalPages: 1);
    }),
    globalPickSearchProvider.overrideWith((ref, q) async {
      asked?.add('pick:${q.text}');
      final items = [for (var i = 5; i > 0; i--) _pick('IP202612000$i')];
      return StockPickSearchResult(items: items, totalElements: items.length, totalPages: 1);
    }),
    globalCountSearchProvider.overrideWith((ref, q) async {
      asked?.add('count:${q.text}');
      return const StockCountSearchResult(items: [], totalElements: 0, totalPages: 0);
    }),
  ],
  child: const MaterialApp(home: GlobalSearchPage()),
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({'guided_tour_done_v1': true}));

  testWidgets('starts with a hint and searches nothing until text is typed', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final asked = <String>[];
    await tester.pumpWidget(_app(container, asked: asked));
    await tester.pumpAndSettle();

    expect(find.text('Search everything'), findsOneWidget);
    expect(asked, isEmpty);
  });

  testWidgets('one search shows products and picks, and hides kinds with nothing found', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final asked = <String>[];
    await tester.pumpWidget(_app(container, asked: asked));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('global-search-field')), '2026');
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pumpAndSettle();

    expect(asked, containsAll(['product:2026', 'pick:2026', 'count:2026']));
    expect(find.text('Island Stories'), findsOneWidget);
    expect(find.text('Stock picks · 5'), findsOneWidget);
    // "All" shows the first three picks and offers the rest.
    expect(find.text('IP2026120005'), findsOneWidget);
    expect(find.text('IP2026120002'), findsNothing);
    expect(find.text('See all'), findsOneWidget);
    expect(find.textContaining('Stock counts ·'), findsNothing);
    expect(find.text('Counts 0'), findsOneWidget);

    await tester.tap(find.text('See all'));
    await tester.pumpAndSettle();
    expect(find.text('IP2026120001'), findsOneWidget);
    expect(find.text('Island Stories'), findsNothing);
  });

  testWidgets('a kind with nothing found says so when it is picked', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(_app(container));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('global-search-field')), 'SC99');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('search-scope-counts')));
    await tester.pumpAndSettle();

    expect(find.text('No stock counts found'), findsOneWidget);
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
