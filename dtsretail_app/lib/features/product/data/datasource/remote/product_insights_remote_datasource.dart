import 'package:dio/dio.dart';
import '../../../../../core/api/api_call_guard.dart';
import '../../../../../core/api/api_exception.dart';
import '../../../domain/entities/product_insights.dart';

/// Reads behind the product page's tabs.
class ProductInsightsRemoteDatasource {
  ProductInsightsRemoteDatasource(this._dio);

  final Dio _dio;

  static const _costPermission = 'PRODUCT_COST_VIEW';

  Future<bool> canViewCost() {
    return guardApiCall(() async {
      final response = await _dio.get('/auth/profile');
      final permissions = (response.data as Map<String, dynamic>)['permissions'] as List?;
      return permissions?.contains(_costPermission) ?? false;
    });
  }

  /// The company's GST percentage: 0 when it is not GST registered, null when
  /// its GST code has no rate set up.
  Future<double?> gstRate(String companyId) {
    return guardApiCall(() async {
      final company = (await _dio.get('/companies/$companyId')).data as Map<String, dynamic>;
      if (company['companyGstYn'] != true) return 0;
      final code = _text(company['gstCode']).toUpperCase();
      final rates = await _dio.get('/reference-codes/companygst', queryParameters: {'companyId': companyId});
      for (final row in (rates.data as List).cast<Map<String, dynamic>>()) {
        if (_text(row['code']).toUpperCase() == code) return (row['value'] as num?)?.toDouble();
      }
      return null;
    });
  }

  Future<StockOverview> stock({
    required String companyId,
    required String productTypeCode,
    required String productCode,
  }) {
    return guardApiCall(() async {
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
      return StockOverview(
        totalOnHand: _int((data['totals'] as Map<String, dynamic>)['totalOnHand']),
        warehouses: [
          for (final row in (data['warehouses'] as List).cast<Map<String, dynamic>>())
            WarehouseStock(
              code: _text(row['warehouseCode']),
              description: _text(row['warehouseDesc']),
              onHand: _int(row['onHand']),
              isLow: row['status'] == 'LOW',
            ),
        ],
      );
    });
  }

  /// Default supplier first, then by priority.
  Future<List<SupplierPrice>> suppliers({
    required String companyId,
    required String productTypeCode,
    required String productCode,
  }) {
    return guardApiCall(() async {
      final response = await _dio.get(
        '/product-suppliers',
        queryParameters: {'companyId': companyId, 'productCode': productCode},
      );
      // The server matches on code alone, which other product types can share.
      final rows = ((response.data as Map<String, dynamic>)['data'] as List)
          .cast<Map<String, dynamic>>()
          .where((row) => row['productTypeCode'] == productTypeCode)
          .toList();
      int rank(Map<String, dynamic> row) =>
          row['defaultYN'] == true ? -1 : (row['suppPriority'] as num?)?.toInt() ?? 1 << 30;
      rows.sort((a, b) {
        final byRank = rank(a).compareTo(rank(b));
        return byRank != 0 ? byRank : _text(a['suppName']).compareTo(_text(b['suppName']));
      });

      final currencies = {for (final row in rows) _text(row['suppCurrCode'])}..remove('');
      final rates = Map.fromEntries(
        await Future.wait(currencies.map((code) async => MapEntry(code, await _rate(companyId, code)))),
      );
      return [for (final row in rows) _supplier(row, rates[_text(row['suppCurrCode'])])];
    });
  }

  SupplierPrice _supplier(Map<String, dynamic> row, ({double rate, bool isLocal})? rate) {
    final price = _double(row['suppPrice']);
    final currency = _text(row['suppCurrCode']);
    final code = _text(row['suppCode']);
    final name = _text(row['suppName']);
    return SupplierPrice(
      code: code,
      name: name.isEmpty ? code : name,
      isDefault: row['defaultYN'] == true,
      currency: currency,
      price: price,
      nett: (row['nettPrice'] as num?)?.toDouble() ?? price,
      discount: _discount(row),
      leadTimeDays: (row['suppLeadTime'] as num?)?.toInt(),
      rate: rate?.rate,
      isLocal: rate?.isLocal ?? false,
    );
  }

  static String _discount(Map<String, dynamic> row) {
    final value = _double(row['discVal']);
    if (value == 0) return '';
    final text = value == value.roundToDouble() ? value.toStringAsFixed(0) : value.toStringAsFixed(2);
    return _text(row['discInd']) == '%' ? '$text%' : text;
  }

  /// Null when the rate cannot be loaded, so prices still show in the
  /// supplier's own currency.
  Future<({double rate, bool isLocal})?> _rate(String companyId, String currency) async {
    try {
      return await guardApiCall(() async {
        final response = await _dio.get(
          '/fx-rates/rate',
          queryParameters: {'companyId': companyId, 'currencyCode': currency},
        );
        final data = (response.data as Map<String, dynamic>)['data'] as Map<String, dynamic>;
        final rate = (data['rate'] as num?)?.toDouble();
        return rate == null ? null : (rate: rate, isLocal: data['matchType'] == 'LOCAL');
      });
    } on ApiException {
      return null;
    }
  }

  /// The latest [limit] movements, newest first.
  Future<List<StockMovement>> movements({
    required String companyId,
    required String productTypeCode,
    required String productCode,
    String? warehouseCode,
    int limit = 15,
  }) {
    return guardApiCall(() async {
      final response = await _dio.get(
        '/inventory/transactions',
        queryParameters: {
          'companyId': companyId,
          'prodType': productTypeCode,
          'productCode': productCode,
          'whseCode': ?warehouseCode,
        },
      );
      return [
        for (final row in (response.data as List).cast<Map<String, dynamic>>().take(limit))
          StockMovement(
            type: _movementType(_text(row['appInd'])),
            date: DateTime.tryParse(_text(row['trxDate'])),
            documentNo: _text(row['docNo']).isEmpty ? _text(row['transId']) : _text(row['docNo']),
            warehouseCode: _text(row['whseCode']),
            quantity: _int(row['quantity']).abs(),
            isOut: _text(row['mode']).toUpperCase() == 'OUT',
            nett: _double(row['nettAmount']),
            cost: _double(row['unitCost']),
          ),
      ];
    });
  }

  /// Older records use other codes for the same kind of document.
  static String _movementType(String code) => switch (code.toUpperCase()) {
    '' => '?',
    'PS' => 'POS',
    'SC' || 'CNT' => 'COUNT',
    'SA' || 'ISA' => 'ADJ',
    final other => other,
  };

  /// Description of [code] in a reference table, or null when it is not there.
  Future<String?> codeDescription({required String companyId, required String table, required String code}) {
    return guardApiCall(() async {
      final response = await _dio.get(
        '/reference-codes/$table/search',
        queryParameters: {'companyId': companyId, 'search': code, 'limit': 50},
      );
      for (final row in (response.data as List).cast<Map<String, dynamic>>()) {
        if (_text(row['code']).toUpperCase() != code.toUpperCase()) continue;
        final description = _text(row['desc']);
        return description.isEmpty ? null : description;
      }
      return null;
    });
  }

  static String _text(Object? value) => value?.toString().trim() ?? '';
  static int _int(Object? value) => (value as num?)?.round() ?? 0;
  static double _double(Object? value) => (value as num?)?.toDouble() ?? 0;
}
