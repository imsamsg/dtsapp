import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/features/stock_pick/data/datasource/remote/stock_pick_remote_datasource.dart';
import 'package:dtsretail_app/features/stock_pick/data/repository/stock_pick_repository_impl.dart';
import 'package:dtsretail_app/features/stock_pick/domain/entities/stock_pick_line.dart';

void main() {
  test('an update deletes removed lines first, then saves the rest under their own numbers', () async {
    final requests = <RequestOptions>[];
    final pick = {
      'companyId': 'BAS', 'branchId': 'BAS1', 'stockPickId': 'IP1', 'status': 'OPEN',
      'details': [
        {'lineNo': 1, 'productCode': 'A', 'prodType': 'BOOK', 'qty': 1},
        {'lineNo': 2, 'productCode': 'B', 'prodType': 'BOOK', 'qty': 1},
      ],
    };
    final dio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            requests.add(options);
            handler.resolve(Response(requestOptions: options, statusCode: 200, data: pick));
          },
        ),
      );

    await StockPickRepositoryImpl(StockPickRemoteDatasource(dio)).update(
      companyId: 'BAS',
      branchId: 'BAS1',
      stockPickId: 'IP1',
      whseCode: 'W',
      lines: const [
        StockPickLine(
          productCode: 'B',
          productTypeCode: 'BOOK',
          productTitle: 'B',
          priceWithGst: 1,
          cost: 1,
          qty: 5,
        ),
      ],
    );

    expect(requests.map((request) => request.method), ['GET', 'POST', 'PUT']);
    expect(requests[1].path, '/inventory/stock-picks/delete-terminal-item');
    expect(requests[1].queryParameters['productCode'], 'A');
    final details = (requests[2].data as Map)['details'] as List;
    expect((details.single as dynamic).lineNo, 2);
  });
}
