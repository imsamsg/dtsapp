import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api/api_exception.dart';
import '../../../shared/warehouse/warehouse_providers.dart';
import '../../authentication/domain/entities/auth_session.dart';
import '../../product/domain/entities/product.dart';
import '../../stock_count/domain/entities/stock_count.dart';
import '../../stock_count/presentation/providers/stock_count_providers.dart';
import '../../stock_pick/domain/entities/stock_pick.dart';
import '../../stock_pick/presentation/providers/stock_pick_providers.dart';
import '../domain/quick_add.dart';

/// The document is gone, approved or closed.
class DocumentNotOpen implements Exception {
  const DocumentNotOpen(this.docNo);
  final String docNo;

  @override
  String toString() => '$docNo is no longer open.';
}

/// Adds one product to a pick or a count through their repositories.
class QuickAddService {
  QuickAddService(this._container, this._session);

  final ProviderContainer _container;
  final AuthSession _session;

  Future<StockPick> openPick(String docNo) async {
    final pick = await _open(
      docNo,
      () => _container.read(getStockPickDetailUsecaseProvider)(
        companyId: _session.companyId,
        branchId: _session.branchId,
        stockPickId: docNo,
      ),
    );
    if (!pick.isOpen) throw DocumentNotOpen(docNo);
    return pick;
  }

  Future<StockCount> openCount(String docNo) async {
    final count = await _open(
      docNo,
      () => _container.read(getStockCountDetailUsecaseProvider)(
        companyId: _session.companyId,
        branchId: _session.branchId,
        stockcntId: docNo,
      ),
    );
    if (!count.isOpen) throw DocumentNotOpen(docNo);
    return count;
  }

  /// The server refusing to read a document means it is not there. Other
  /// failures, such as no signal, say nothing about it.
  Future<T> _open<T>(String docNo, Future<T> Function() read) async {
    try {
      return await read();
    } on ApiValidationException {
      throw DocumentNotOpen(docNo);
    }
  }

  /// A new pick in [warehouse] when [docNo] is null.
  Future<QuickAddDoc> addToPick({String? docNo, required String warehouse, required Product product, required double qty}) async {
    final repository = _container.read(stockPickRepositoryProvider);
    final StockPick saved;
    final int items;
    if (docNo == null) {
      final lines = addToPickLines(const [], product, qty);
      saved = await repository.create(
        companyId: _session.companyId,
        branchId: _session.branchId,
        whseCode: warehouse,
        lines: lines,
      );
      items = lines.length;
    } else {
      final pick = await openPick(docNo);
      final lines = addToPickLines(pick.lines, product, qty);
      saved = await repository.update(
        companyId: _session.companyId,
        branchId: _session.branchId,
        stockPickId: docNo,
        whseCode: pick.whseCode,
        lines: lines,
      );
      warehouse = pick.whseCode;
      items = lines.length;
    }
    _container.invalidate(stockPickSearchProvider);
    _container.invalidate(stockPickDetailProvider);
    return QuickAddDoc(
      type: QuickAddType.pick,
      docNo: docNo ?? saved.stockPickId,
      warehouse: warehouse,
      itemCount: items,
    );
  }

  /// A new count in [warehouse] when [docNo] is null.
  Future<QuickAddDoc> addToCount({
    String? docNo,
    required String warehouse,
    required Product product,
    required double qty,
    required String shelf,
  }) async {
    final count = docNo == null ? null : await openCount(docNo);
    final whse = count?.whseCode ?? warehouse;
    var lines = addToCountLines(count?.lines ?? const [], product, shelf, qty);
    // As the count page does for a new line: the server only adjusts stock for
    // lines that carry the system quantity.
    final at = lines.indexWhere((l) => l.isProduct(product.productTypeCode, product.productCode));
    if (lines[at].compQty == null) {
      try {
        final onHand = await _container.read(stockOnHandProvider)(
          companyId: _session.companyId,
          branchId: _session.branchId,
          warehouseCode: whse,
          productTypeCode: product.productTypeCode,
          productCode: product.productCode,
        );
        lines = [...lines]..[at] = lines[at].copyWith(compQty: onHand);
      } on ApiException {
        // The count page reads it again before approval.
      }
    }
    var number = docNo;
    if (count == null) {
      final created = await _container.read(createStockCountUsecaseProvider)(
        companyId: _session.companyId,
        branchId: _session.branchId,
        cntType: 'CNT',
        whseCode: whse,
        lines: lines,
        userId: _session.loginId,
      );
      number = created.stockcntId;
    } else {
      // The update replaces every line, so all of them go back.
      await _container.read(updateStockCountUsecaseProvider)(
        companyId: _session.companyId,
        branchId: _session.branchId,
        stockcntId: count.stockcntId,
        cntType: count.cntType,
        whseCode: whse,
        lines: lines,
        userId: _session.loginId,
      );
    }
    _container.invalidate(stockCountSearchProvider);
    _container.invalidate(stockCountDetailProvider);
    return QuickAddDoc(
      type: QuickAddType.count,
      docNo: number!,
      warehouse: whse,
      shelf: shelf,
      itemCount: lines.length,
    );
  }
}
