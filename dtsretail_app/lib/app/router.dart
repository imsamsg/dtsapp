import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../features/authentication/presentation/pages/login_page.dart';
import '../features/authentication/presentation/providers/auth_providers.dart';
import '../features/dashboard/presentation/pages/dashboard_page.dart';
import '../features/notifications/domain/app_notification.dart';
import '../features/notifications/presentation/pages/notifications_page.dart';
import '../features/pos_shift/domain/entities/pos_shift.dart';
import '../features/pos_shift/presentation/pages/pos_shift_detail_page.dart';
import '../features/pos_shift/presentation/pages/pos_shift_list_page.dart';
import '../features/pos_shift/presentation/pages/pos_shift_lookup_page.dart';
import '../features/product/presentation/pages/product_detail_page.dart';
import '../features/product/domain/entities/product_filter.dart';
import '../features/product/presentation/pages/product_edit_page.dart';
import '../features/product/presentation/pages/product_filter_page.dart';
import '../features/product/presentation/pages/product_list_page.dart';
import '../features/purchase_receive/domain/scanned_invoice.dart';
import '../features/purchase_receive/presentation/receive_page.dart';
import '../features/purchase_receive/presentation/receive_suppliers_page.dart';
import '../features/settings/presentation/pages/settings_page.dart';
import '../features/stock_count/presentation/pages/stock_count_detail_page.dart';
import '../features/stock_count/presentation/pages/stock_count_form_page.dart';
import '../features/stock_count/presentation/pages/stock_count_list_page.dart';
import '../features/stock_pick/presentation/pages/stock_pick_detail_page.dart';
import '../features/stock_pick/presentation/pages/stock_pick_form_page.dart';
import '../features/stock_pick/presentation/pages/stock_pick_list_page.dart';
import '../features/startup/startup_page.dart';
import '../features/stock_balance/domain/stock_balance.dart';
import '../features/stock_balance/presentation/stock_balance_page.dart';
import '../features/stock_balance/presentation/stock_item_page.dart';
import '../features/profile/my_profile_page.dart';
import '../features/profile/staff_page.dart';
import '../shared/widgets/app_shell.dart';
import '../features/search/global_search_page.dart';

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: StartupPage.path,
    refreshListenable: _AuthStateListenable(ref),
    redirect: (context, state) {
      final authState = ref.read(authStateProvider);
      final isAuthenticated = authState is AuthAuthenticated;
      final isLoggingIn = state.matchedLocation == '/login';

      // The loading screen stays until the sign-in is known, and at least a moment so it does not flash.
      if (state.matchedLocation == StartupPage.path) {
        if (authState is AuthLoading || !ref.read(startupShownProvider)) return null;
        return isAuthenticated ? '/dashboard' : '/login';
      }
      if (authState is AuthLoading) return null;
      if (!isAuthenticated && !isLoggingIn) return '/login';
      if (isAuthenticated && isLoggingIn) return '/dashboard';
      return null;
    },
    routes: [
      GoRoute(path: StartupPage.path, builder: (context, state) => const StartupPage()),
      GoRoute(path: '/login', builder: (context, state) => const LoginPage()),
      ShellRoute(
        builder: (context, state, child) => AppShell(currentPath: state.uri.path, child: child),
        routes: [
          GoRoute(path: '/dashboard', builder: (context, state) => const DashboardPage()),
          GoRoute(
            path: '/products',
            builder: (context, state) => ProductListPage(initialSearch: state.uri.queryParameters['barcode']),
            routes: [
              GoRoute(
                path: 'filter',
                builder: (context, state) =>
                    ProductFilterPage(initial: state.extra as ProductFilter? ?? const ProductFilter()),
              ),
              GoRoute(
                path: ':companyId/:productTypeCode/:productCode',
                builder: (context, state) => ProductDetailPage(
                  companyId: state.pathParameters['companyId']!,
                  productTypeCode: state.pathParameters['productTypeCode']!,
                  productCode: state.pathParameters['productCode']!,
                ),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (context, state) => ProductEditPage(
                      companyId: state.pathParameters['companyId']!,
                      productTypeCode: state.pathParameters['productTypeCode']!,
                      productCode: state.pathParameters['productCode']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: StockBalancePage.path,
            builder: (context, state) => StockBalancePage(initialSearch: state.uri.queryParameters['search']),
            routes: [
              GoRoute(
                path: ':companyId/:productTypeCode/:productCode',
                builder: (context, state) => StockItemPage(
                  companyId: state.pathParameters['companyId']!,
                  productTypeCode: state.pathParameters['productTypeCode']!,
                  productCode: state.pathParameters['productCode']!,
                  product: state.extra as ProductBalance?,
                ),
              ),
            ],
          ),
          GoRoute(
            path: '/stock-counts',
            builder: (context, state) => const StockCountListPage(),
            routes: [
              GoRoute(
                path: 'new',
                builder: (context, state) => StockCountFormPage(
                  companyId: state.uri.queryParameters['companyId'],
                  branchId: state.uri.queryParameters['branchId'],
                  stockcntId: state.uri.queryParameters['stockcntId'],
                  whseCode: state.uri.queryParameters['whseCode'],
                ),
              ),
              GoRoute(
                path: ':companyId/:branchId/:stockcntId',
                builder: (context, state) => StockCountDetailPage(
                  companyId: state.pathParameters['companyId']!,
                  branchId: state.pathParameters['branchId']!,
                  stockcntId: state.pathParameters['stockcntId']!,
                ),
              ),
            ],
          ),
          GoRoute(
            path: '/stock-picks',
            builder: (context, state) => const StockPickListPage(),
            routes: [
              GoRoute(
                path: 'new',
                builder: (context, state) => StockPickFormPage(
                  companyId: state.uri.queryParameters['companyId'],
                  branchId: state.uri.queryParameters['branchId'],
                  stockPickId: state.uri.queryParameters['stockPickId'],
                  whseCode: state.uri.queryParameters['whseCode'],
                ),
              ),
              GoRoute(
                path: ':companyId/:branchId/:stockPickId',
                builder: (context, state) => StockPickDetailPage(
                  companyId: state.pathParameters['companyId']!,
                  branchId: state.pathParameters['branchId']!,
                  stockPickId: state.pathParameters['stockPickId']!,
                ),
              ),
            ],
          ),
          GoRoute(
            path: '/pos-shifts',
            builder: (context, state) => const PosShiftListPage(),
            routes: [
              GoRoute(
                path: 'detail',
                builder: (context, state) => PosShiftDetailPage(shift: state.extra as PosShift),
              ),
              GoRoute(
                path: 'find',
                builder: (context, state) => PosShiftLookupPage(
                  shift: ShiftReference.fromQuery(state.uri.queryParameters),
                ),
              ),
            ],
          ),
          GoRoute(
            path: '/receive',
            builder: (context, state) => const ReceiveSuppliersPage(),
            routes: [
              GoRoute(
                path: ':suppCode',
                builder: (context, state) => ReceivePage(
                  suppCode: state.pathParameters['suppCode']!,
                  scan: state.extra is ScannedInvoice ? state.extra as ScannedInvoice : null,
                ),
              ),
            ],
          ),
          GoRoute(
            path: GlobalSearchPage.path,
            builder: (context, state) => GlobalSearchPage(
              initialText: state.uri.queryParameters['q'],
              scanned: state.uri.queryParameters['scan'] == '1',
              initialScope: SearchScope.values.asNameMap()[state.uri.queryParameters['scope']] ?? SearchScope.all,
            ),
          ),
          GoRoute(path: '/notifications', builder: (context, state) => const NotificationsPage()),
          GoRoute(path: '/settings', builder: (context, state) => const SettingsPage()),
          GoRoute(
            path: MyProfilePage.path,
            builder: (context, state) => const MyProfilePage(),
            routes: [GoRoute(path: 'staff', builder: (context, state) => const StaffPage())],
          ),
        ],
      ),
    ],
  );
});

class _AuthStateListenable extends ChangeNotifier {
  _AuthStateListenable(this._ref) {
    _ref.listen(authStateProvider, (previous, next) => notifyListeners());
    _ref.listen(startupShownProvider, (previous, next) => notifyListeners());
  }
  final Ref _ref;
}
