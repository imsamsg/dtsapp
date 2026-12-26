import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:dtsretail_app/features/product/data/datasource/remote/product_insights_remote_datasource.dart';
import 'package:flutter_test/flutter_test.dart';

class _Adapter implements HttpClientAdapter {
  _Adapter(this.responses);
  final Map<String, Object?> responses;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? body, Future<void>? cancel) async {
    requests.add(options);
    final data = responses[options.path];
    return ResponseBody.fromString(
      jsonEncode(data),
      data == null ? 500 : 200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  (ProductInsightsRemoteDatasource, _Adapter) build(Map<String, Object?> responses) {
    final adapter = _Adapter(responses);
    return (ProductInsightsRemoteDatasource(Dio()..httpClientAdapter = adapter), adapter);
  }

  test('cost needs the server permission', () async {
    final (allowed, _) = build({
      '/auth/profile': {
        'permissions': ['PRODUCT_COST_VIEW'],
      },
    });
    final (refused, _) = build({
      '/auth/profile': {'permissions': <String>[]},
    });
    expect(await allowed.canViewCost(), isTrue);
    expect(await refused.canViewCost(), isFalse);
  });

  test('reads the GST rate of the company code', () async {
    final rates = [
      {'code': 'ZR', 'value': 0},
      {'code': 'SR', 'value': 9},
    ];
    final (registered, adapter) = build({
      '/companies/BAS': {'companyGstYn': true, 'gstCode': 'SR'},
      '/reference-codes/companygst': rates,
    });
    final (unregistered, _) = build({
      '/companies/BAS': {'companyGstYn': false, 'gstCode': 'SR'},
    });
    final (unknown, _) = build({
      '/companies/BAS': {'companyGstYn': true, 'gstCode': 'XX'},
      '/reference-codes/companygst': rates,
    });
    expect(await registered.gstRate('BAS'), 9);
    expect(adapter.requests.last.queryParameters, {'companyId': 'BAS'});
    expect(await unregistered.gstRate('BAS'), 0);
    expect(await unknown.gstRate('BAS'), isNull);
  });

  test('lists the default supplier first and survives a missing rate', () async {
    Map<String, Object?> row(String code, String type, {bool isDefault = false, int? priority}) => {
      'productTypeCode': type, 'suppCode': code, 'suppName': code, 'suppCurrCode': 'USD', 'defaultYN': isDefault,
      'suppPriority': priority, 'suppPrice': 20, 'nettPrice': 18, 'discInd': '%', 'discVal': 10,
    };
    final (source, _) = build({
      '/product-suppliers': {
        'data': [
          row('B', 'BOOK', priority: 2),
          row('OTHER', 'MAGAZINE'),
          row('A', 'BOOK', priority: 1),
          row('MAIN', 'BOOK', isDefault: true, priority: 9),
        ],
      },
    });
    final suppliers = await source.suppliers(companyId: 'BAS', productTypeCode: 'BOOK', productCode: 'P1');
    expect(suppliers.map((s) => s.code), ['MAIN', 'A', 'B']);
    expect(suppliers.first.discount, '10%');
    expect(suppliers.first.rate, isNull);
  });

  test('keeps the latest movements and sends the warehouse only when one is chosen', () async {
    final (source, adapter) = build({
      '/inventory/transactions': [
        for (var i = 0; i < 20; i++)
          {'transId': 'T$i', 'docNo': i == 0 ? 'PS1' : null, 'appInd': 'PS', 'mode': 'OUT', 'quantity': 1,
            'trxDate': '2026-12-25', 'nettAmount': 50.0, 'unitCost': 27.33},
      ],
    });
    final movements = await source.movements(companyId: 'BAS', productTypeCode: 'BOOK', productCode: 'P1');
    expect(movements, hasLength(15));
    expect(movements.first.type, 'POS');
    expect(movements.first.documentNo, 'PS1');
    expect(movements[1].documentNo, 'T1');
    expect(adapter.requests.single.queryParameters.containsKey('whseCode'), isFalse);

    await source.movements(companyId: 'BAS', productTypeCode: 'BOOK', productCode: 'P1', warehouseCode: 'BB');
    expect(adapter.requests.last.queryParameters['whseCode'], 'BB');
  });
}
