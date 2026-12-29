// test/features/stock_pick/presentation/pages/stock_pick_detail_page_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/core/api/api_exception.dart';
import 'package:dtsretail_app/features/stock_pick/domain/entities/stock_pick.dart';
import 'package:dtsretail_app/features/stock_pick/domain/entities/stock_pick_line.dart';
import 'package:dtsretail_app/features/stock_pick/domain/repository/stock_pick_repository.dart';
import 'package:dtsretail_app/features/stock_pick/presentation/pages/stock_pick_detail_page.dart';
import 'package:dtsretail_app/features/stock_pick/presentation/providers/stock_pick_providers.dart';

const _line = StockPickLine(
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
  stockPickId: 'IP0001',
  status: 'OPEN',
  whseCode: 'BBPOS',
  stockPickDate: '2026-07-24',
  totalItems: 1,
  totalQty: 3,
  totalNettPrice: 30,
  totalNettCost: 15,
  dateUpdated: '2026-07-24T10:00:00',
  lines: [_line],
);

const _closedPick = StockPick(
  companyId: 'BAS',
  branchId: 'BAS1',
  stockPickId: 'IP0002',
  status: 'CLOSED',
  whseCode: 'BBPOS',
  stockPickDate: '2026-07-24',
  totalItems: 1,
  totalQty: 3,
  totalNettPrice: 30,
  totalNettCost: 15,
  dateUpdated: '2026-07-24T10:00:00',
  lines: [_line],
);

class _FakeStockPickRepository implements StockPickRepository {
  _FakeStockPickRepository({this.detail, this.error, this.deleteError});
  final StockPick? detail;
  final ApiException? error;
  final Object? deleteError;
  final List<String> deletedIds = [];

  @override
  Future<StockPickSearchResult> search({
    required String companyId,
    required String branchId,
    String? status,
    String? warehouse,
    String? search,
    int page = 0,
    int size = 20,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<StockPick> getDetail({required String companyId, required String branchId, required String stockPickId}) async {
    if (error != null) throw error!;
    return detail!;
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
  Future<void> delete({required String companyId, required String branchId, required String stockPickId}) async {
    if (deleteError != null) throw deleteError!;
    deletedIds.add(stockPickId);
  }
}

void main() {
  Widget buildPage(StockPickRepository repo, {String stockPickId = 'IP0001'}) {
    return ProviderScope(
      overrides: [stockPickRepositoryProvider.overrideWithValue(repo)],
      child: MaterialApp(
        home: StockPickDetailPage(companyId: 'BAS', branchId: 'BAS1', stockPickId: stockPickId),
      ),
    );
  }

  testWidgets('shows a loading indicator while fetching', (tester) async {
    await tester.pumpWidget(buildPage(_FakeStockPickRepository(detail: _openPick)));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('shows the status, warehouse, totals, and line items once loaded', (tester) async {
    await tester.pumpWidget(buildPage(_FakeStockPickRepository(detail: _openPick)));
    await tester.pumpAndSettle();

    expect(find.text('Open'), findsOneWidget);
    expect(find.textContaining('BBPOS'), findsOneWidget);
    expect(find.text('Existing Product'), findsOneWidget);
    expect(find.text('Qty 3'), findsOneWidget);
  });

  testWidgets('shows an error view on failure', (tester) async {
    await tester.pumpWidget(
      buildPage(_FakeStockPickRepository(error: const NetworkException('Unable to reach the server. Check your connection.'))),
    );
    await tester.pumpAndSettle();

    expect(find.text('Unable to reach the server. Check your connection.'), findsOneWidget);
  });

  testWidgets('shows Edit and Delete for an OPEN pick', (tester) async {
    await tester.pumpWidget(buildPage(_FakeStockPickRepository(detail: _openPick)));
    await tester.pumpAndSettle();

    expect(find.text('Continue pick'), findsOneWidget);
    expect(find.byIcon(Icons.delete_outline), findsOneWidget);
  });

  testWidgets('hides Edit and Delete for a CLOSED pick', (tester) async {
    await tester.pumpWidget(buildPage(_FakeStockPickRepository(detail: _closedPick), stockPickId: 'IP0002'));
    await tester.pumpAndSettle();

    expect(find.text('Continue pick'), findsNothing);
    expect(find.byIcon(Icons.delete_outline), findsNothing);
  });

  testWidgets('Delete asks for confirmation, then deletes and pops', (tester) async {
    final repo = _FakeStockPickRepository(detail: _openPick);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [stockPickRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const StockPickDetailPage(companyId: 'BAS', branchId: 'BAS1', stockPickId: 'IP0001'),
                    ),
                  ),
                  child: const Text('Open Detail'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open Detail'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    expect(find.text('Delete this stock pick?'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(repo.deletedIds, ['IP0001']);
    expect(find.text('Open Detail'), findsOneWidget);
  });

  testWidgets('Delete shows an error snackbar and stays on the page when delete fails', (tester) async {
    final repo = _FakeStockPickRepository(detail: _openPick, deleteError: Exception('server exploded'));

    await tester.pumpWidget(buildPage(repo));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    expect(find.text('Delete this stock pick?'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(repo.deletedIds, isEmpty);
    expect(find.textContaining('Failed to delete'), findsOneWidget);
    // still on the detail page, not popped
    expect(find.text('Existing Product'), findsOneWidget);
  });

  testWidgets('Cancel on the delete confirmation does not delete', (tester) async {
    final repo = _FakeStockPickRepository(detail: _openPick);
    await tester.pumpWidget(buildPage(repo));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(repo.deletedIds, isEmpty);
  });
}
