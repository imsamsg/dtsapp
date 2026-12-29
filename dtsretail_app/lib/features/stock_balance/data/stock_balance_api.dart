import 'package:dio/dio.dart';
import '../../../core/api/api_call_guard.dart';
import '../domain/stock_balance.dart';
import '../domain/stock_history.dart';

class StockBalanceApi {
  StockBalanceApi(this._dio);

  final Dio _dio;

  static const _pageSize = 20;

  Future<ProductBalancePage> search(StockQuery query, {int page = 0}) => guardApiCall(() async {
    final response = await _dio.get(
      '/inventory/stock-balances/products',
      queryParameters: {
        'companyId': query.companyId,
        if (query.text.isNotEmpty) 'search': query.text,
        'level': query.filter.apiValue,
        'productTypeCode': ?query.productTypeCode,
        'categoryCode': ?query.categoryCode,
        'warehouseCode': ?query.warehouse,
        'sortBy': query.sort.apiValue,
        'descending': query.sort.descending,
        'page': page,
        'size': _pageSize,
      },
    );
    final data = (response.data as Map<String, dynamic>)['data'] as Map<String, dynamic>;
    return ProductBalancePage(
      total: _int(data['totalElements']),
      isLast: page + 1 >= _int(data['totalPages']),
      items: [
        for (final row in _rows(data['content']))
          ProductBalance(
            companyId: query.companyId,
            productTypeCode: _text(row['productTypeCode']),
            productCode: _text(row['productCode']),
            title: _text(row['productTitle']),
            barcode: _text(row['barcode']),
            imageUrl: _image(row['imageUrl']),
            onHand: _int(row['onHand']),
            available: _int(row['available']),
            warehouses: [
              for (final w in _rows(row['warehouses']))
                WarehouseQty(
                  code: _text(w['warehouseCode']),
                  onHand: _int(w['onHand']),
                  minimum: _int(w['minQty']),
                  isLow: w['low'] == true,
                ),
            ],
          ),
      ],
    );
  });

  Future<StockItem> item({required String companyId, required String productTypeCode, required String productCode}) =>
      guardApiCall(() async {
        final response = await _dio.get(
          '/inventory/stock-balances/item-overview',
          queryParameters: {
            'companyId': companyId,
            'productTypeCode': productTypeCode,
            'productCode': productCode,
            'ledgerLimit': 1,
          },
        );
        final data = (response.data as Map<String, dynamic>)['data'] as Map<String, dynamic>;
        final product = data['product'] as Map<String, dynamic>;
        final totals = data['totals'] as Map<String, dynamic>;
        return StockItem(
          title: _text(product['title']),
          barcode: _text(product['barcode']),
          publisher: _text(product['publisher']),
          imageUrl: _image(product['imageUrl']),
          total: StockFigures(
            onHand: _int(totals['totalOnHand']),
            available: _int(totals['availableForSale']),
            incoming: _int(totals['inTransitTotal']),
          ),
          warehouses: {
            for (final w in _rows(data['warehouses']))
              _text(w['warehouseCode']): StockFigures(
                onHand: _int(w['onHand']),
                available: _int(w['availQty']),
                incoming: _int(w['openPoQty']) + _int(w['transitIn']),
                minimum: _int(w['minBaseQty']),
                isLow: _int(w['reorderGap']) < 0,
              ),
          },
        );
      });

  /// Every ledger line of the product, in all warehouses.
  Future<List<StockLedgerLine>> ledger({
    required String companyId,
    required String productTypeCode,
    required String productCode,
  }) => guardApiCall(() async {
    final response = await _dio.get(
      '/inventory/transactions',
      queryParameters: {'companyId': companyId, 'prodType': productTypeCode, 'productCode': productCode},
    );
    return [
      for (final row in _rows(response.data))
        (
          type: _text(row['appInd']).toUpperCase(),
          date: DateTime.tryParse(_text(row['trxDate'])),
          enteredAt: _serverTime(row['dateCreated']),
          documentNo: _text(row['docNo']).isEmpty ? _text(row['transId']) : _text(row['docNo']),
          transId: _text(row['transId']),
          lineNo: _int(row['lineNo']),
          warehouse: _text(row['whseCode']),
          change: _change(row),
          reference: _text(row['reference']),
          enteredBy: _text(row['createdBy']),
        ),
    ];
  });

  /// New records keep the quantity positive and the direction in `mode`. Old
  /// POS ones carry the sign on the quantity.
  static int _change(Map<String, dynamic> row) {
    final quantity = _int(row['quantity']);
    return switch (_text(row['mode']).toUpperCase()) {
      'OUT' => -quantity.abs(),
      'IN' => quantity.abs(),
      _ => quantity,
    };
  }

  /// The server's clock runs on UTC and sends no offset.
  static DateTime? _serverTime(Object? value) {
    final parsed = DateTime.tryParse(_text(value));
    if (parsed == null || parsed.isUtc) return parsed?.toLocal();
    return DateTime.parse('${_text(value)}Z').toLocal();
  }

  static List<Map<String, dynamic>> _rows(Object? value) => (value as List? ?? const []).cast<Map<String, dynamic>>();
  static String _text(Object? value) => value?.toString().trim() ?? '';
  static String? _image(Object? value) => _text(value).isEmpty ? null : _text(value);
  static int _int(Object? value) => (value as num?)?.round() ?? 0;
}
