import 'package:dtsretail_app/features/authentication/domain/entities/auth_session.dart';
import 'package:dtsretail_app/features/authentication/presentation/providers/auth_providers.dart';
import 'package:dtsretail_app/features/purchase_receive/data/receive_repository.dart';
import 'package:dtsretail_app/features/purchase_receive/domain/receive_models.dart';
import 'package:dtsretail_app/features/purchase_receive/presentation/receive_page.dart';
import 'package:dtsretail_app/shared/warehouse/current_warehouse.dart';
import 'package:dtsretail_app/shared/warehouse/warehouse_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

PoLine _line(int no, {double price = 10, String disc = '%', double discVal = 0}) => PoLine.fromJson({
  'docNo': 'PO1', 'subDocNo': '00', 'lineNo': no, 'prodTypeCode': 'BOOK', 'prodCode': 'P$no', 'prodDesc': 'Item $no',
  'outstandingQty': 5, 'unitPrice': price, 'discInd': disc, 'discVal': discVal, 'warehouse': 'W01',
  'headerGstAmt': 9, 'headerSubTotal': 100,
});

class _FakeRepo implements ReceiveRepository {
  final actions = <String>[];
  bool refuseStock = true;

  @override
  Future<List<PoLine>> outstandingLines(String companyId, String branchId, String suppCode) async => [_line(1)];

  @override
  Future<PoTerms> terms(String companyId, String branchId, String docNo, String subDocNo) async =>
      (currCode: 'SGD', exchRate: 1.0, gstCode: 'SR');

  @override
  Future<String> create(Map<String, dynamic> payload, String userId) async {
    actions.add('create ${payload['docAmountFC']} ${payload['gstAmount']}');
    return 'PM1';
  }

  @override
  Future<void> approve(String companyId, String branchId, String id, String userId) async => actions.add('approve $id');

  @override
  Future<void> updateStock(String companyId, String branchId, String id, String userId) async {
    if (refuseStock) {
      refuseStock = false;
      throw StateError('down');
    }
    actions.add('stock $id');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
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
  test('totals round each line as the server does, and tax is on top', () {
    final lines = [_line(1, price: 0.335, discVal: 0), _line(2, price: 10, discVal: 10), _line(3, disc: r'$', discVal: 1)];
    final received = {lines[0].key: 3.0, lines[1].key: 2.0};
    final totals = ReceiveTotals(lines, received, 9);

    expect(totals.items.length, 2);
    expect(totals.amount, 19.01); // round2(1.005) + 18.00
    expect(totals.gst, 1.7109);
    expect(lines.first.gstRate, 9);

    final payload = buildReceivePayload(
      companyId: 'BAS', branchId: 'BAS1', suppCode: 'S1', warehouseCode: 'W01', currCode: 'USD', exchRate: 1.35,
      gstCode: 'SR', supplierDocNo: '', date: DateTime(2026, 12, 25), totals: totals, received: received,
    );
    expect(payload['docAmountLC'], 25.66);
    expect(payload['suppDocNo'], isNull);
    expect((payload['details'] as List).last, containsPair('poLineNO', 2));
  });

  testWidgets('a failed stock update can be retried without receiving twice', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = _FakeRepo();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((ref) => _Auth()),
          receiveRepositoryProvider.overrideWithValue(repo),
          currentWarehouseProvider.overrideWith((ref) => 'W01'),
          warehousesProvider('BAS').overrideWith((ref) async => const []),
        ],
        child: const MaterialApp(home: ReceivePage(suppCode: 'S1')),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('All arrived'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Review receipt'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Receive & update stock'));
    await tester.pumpAndSettle();
    expect(find.textContaining('PM1 is saved but stock was not updated'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(repo.actions, ['create 50.0 4.5', 'approve PM1', 'stock PM1']);
  });
}
