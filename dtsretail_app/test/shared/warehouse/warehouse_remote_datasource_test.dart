import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:dtsretail_app/shared/warehouse/warehouse_remote_datasource.dart';
import 'package:flutter_test/flutter_test.dart';

class _Adapter implements HttpClientAdapter {
  _Adapter(this.body);
  final Object body;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => ResponseBody.fromString(
    jsonEncode(body),
    200,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );

  @override
  void close({bool force = false}) {}
}

void main() {
  test('only active warehouses can be chosen', () async {
    final dio = Dio()
      ..httpClientAdapter = _Adapter([
        {'warehouseCode': 'BB', 'warehouseDesc': 'Bras Basah', 'branchId': 'HQ', 'activeYN': true},
        {'warehouseCode': 'OLD', 'warehouseDesc': 'Closed shop', 'branchId': 'HQ', 'activeYN': false},
        {'warehouseCode': 'WH', 'warehouseDesc': 'Warehouse', 'branchId': 'HQ'},
      ]);

    final list = await WarehouseRemoteDatasource(dio).getAll(companyId: 'BAS');

    expect(list.map((w) => w.whse), ['BB', 'WH']);
  });
}
