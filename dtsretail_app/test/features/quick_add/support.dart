import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:dtsretail_app/core/api/dio_client.dart';
import 'package:dtsretail_app/features/authentication/domain/entities/auth_session.dart';
import 'package:dtsretail_app/features/authentication/presentation/providers/auth_providers.dart';
import 'package:dtsretail_app/features/product/domain/entities/product.dart';
import 'package:dtsretail_app/features/product/presentation/providers/product_insights_providers.dart';
import 'package:dtsretail_app/features/quick_add/presentation/quick_add_flow.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const product = Product(
  companyId: 'BAS',
  productTypeCode: 'BOOK',
  productCode: 'BK1',
  productBarcode: '9789810912345',
  productTitle: 'The Harbour Clockmaker',
  productBrand: 'Tidewater',
  isEnabled: true,
  isDiscontinued: false,
  priceWithGst: 24.9,
  priceWithoutGst: 22.8,
  cost: 13.2,
  uom: 'CPY',
  qtyOnHand: 42,
);

typedef Call = ({String method, String path, Map<String, dynamic> query, Object? body});

Map<String, dynamic> pickLine(int lineNo, String code, num qty) => {
  'lineNo': lineNo,
  'productCode': code,
  'prodType': 'BOOK',
  'productTitle': code,
  'qty': qty,
};

Map<String, dynamic> countLine(String code, num qty, [Map<String, num> shelves = const {}]) => {
  'productCode': code,
  'productTypeCode': 'BOOK',
  'productTitle': code,
  'countQty': qty,
  if (shelves.isNotEmpty)
    'shelves': [for (final e in shelves.entries) {'shelfId': e.key, 'quantity': e.value}],
};

/// Answers the calls Quick Add makes and keeps a note of them.
class FakeServer implements HttpClientAdapter {
  final calls = <Call>[];

  /// Open documents by number, as their lines.
  final picks = <String, List<Map<String, dynamic>>>{};
  final counts = <String, List<Map<String, dynamic>>>{};
  final drafts = <Map<String, dynamic>>[];

  List<Call> sent(String method, [String part = '']) =>
      [for (final c in calls) if (c.method == method && c.path.contains(part)) c];

  Map<String, dynamic> _pick(String id) => {
    'companyId': 'BAS',
    'branchId': 'BAS1',
    'stockPickId': id,
    'status': 'OPEN',
    'whseCode': 'MAIN',
    'stockPickDate': '2026-12-31',
    'totalItems': picks[id]!.length,
    'details': picks[id],
  };

  Map<String, dynamic> _count(String id) => {
    'companyId': 'BAS',
    'branchId': 'BAS1',
    'stockcntId': id,
    'cntType': 'CNT',
    'status': 'OPEN',
    'whseCode': 'ORCH',
    'stockcntDate': '2026-12-31',
    'totalItems': counts[id]!.length,
    'details': counts[id],
  };

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    final path = options.path;
    final method = options.method;
    final body = options.data == null ? null : jsonDecode(jsonEncode(options.data));
    calls.add((method: method, path: path, query: options.queryParameters, body: body));
    ResponseBody reply(Object? data, [int status = 200]) => ResponseBody.fromString(
      data == null ? '' : jsonEncode(data),
      status,
      headers: {'content-type': ['application/json']},
    );
    final last = path.split('/').last;
    if (path == '/inventory/warehouses') {
      return reply([
        {'warehouseCode': 'MAIN', 'warehouseDesc': 'Main Store', 'branchId': 'BAS1', 'activeYN': true},
        {'warehouseCode': 'ORCH', 'warehouseDesc': 'Orchard', 'branchId': 'BAS1', 'activeYN': true},
        {'warehouseCode': 'OLD', 'warehouseDesc': 'Closed Store', 'branchId': 'BAS1', 'activeYN': false},
      ]);
    }
    if (path == '/inventory/stock-levels') {
      return reply([{'warehouseCode': 'ORCH', 'branchId': 'BAS1', 'qtyOnHandGood': 9}]);
    }
    if (path.startsWith('/inventory/stock-picks')) {
      if (last == 'search') {
        return reply({'content': [for (final id in picks.keys) _pick(id)], 'totalElements': picks.length, 'totalPages': 1});
      }
      if (method == 'POST') {
        picks['IP9'] = [...(body['details'] as List).cast()];
        return reply(_pick('IP9'));
      }
      if (!picks.containsKey(last)) return reply({'message': 'Not found'}, 404);
      if (method == 'PUT') picks[last] = [...(body['details'] as List).cast()];
      return reply(_pick(last));
    }
    if (path.startsWith('/inventory/stock-counts')) {
      if (last == 'search') {
        return reply({
          'data': {'content': [for (final id in counts.keys) _count(id)], 'totalElements': counts.length, 'totalPages': 1},
        });
      }
      if (method == 'POST') {
        counts['SC9'] = [...(body['details'] as List).cast()];
        return reply({'data': _count('SC9')});
      }
      if (!counts.containsKey(last)) return reply({'message': 'Not found'}, 404);
      if (method == 'PUT') counts[last] = [...(body['details'] as List).cast()];
      return reply({'data': _count(last)});
    }
    if (path.startsWith('/inventory/stock-adjustments')) {
      if (last == 'context') {
        return reply({
          'reasons': [{'code': 'DAMAGED', 'label': 'Damaged', 'defaultMode': 'DECREASE'}],
          'product': {'onHand': 3},
        });
      }
      if (last == 'drafts') return reply(drafts);
      if (method == 'DELETE') return reply(null, 204);
      final approved = last == 'approve' || (body is Map && body['draft'] == false);
      return reply({'docNo': 'SA1', 'status': approved ? 'APPROVED' : 'DRAFT'});
    }
    if (path == '/inventory/stock-balances/item-overview') {
      return reply({
        'data': {
          'product': {'title': product.productTitle},
          'totals': {'totalOnHand': 42},
          'warehouses': [
            {'warehouseCode': 'MAIN', 'onHand': 30},
            {'warehouseCode': 'ORCH', 'onHand': 9},
          ],
        },
      });
    }
    if (path == '/inventory/transactions') return reply(<Object>[]);
    return reply({'message': 'Not found'}, 404);
  }

  @override
  void close({bool force = false}) {}
}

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

List<Override> overrides(FakeServer server) => [
  dioClientProvider.overrideWith((ref) => Dio()..httpClientAdapter = server),
  authStateProvider.overrideWith((ref) => _Auth()),
  canViewCostProvider.overrideWith((ref) async => false),
];

Future<void> phone(WidgetTester tester, [Size size = const Size(400, 900)]) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// A page with one button that quick-adds [product].
Future<void> pumpQuickAdd(WidgetTester tester, FakeServer server) async {
  await phone(tester);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides(server),
      child: MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) =>
                TextButton(onPressed: () => startQuickAdd(context, product), child: const Text('Go')),
          ),
        ),
      ),
    ),
  );
}

Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}
