import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/features/stock_pick/data/models/stock_pick_dto.dart';
import 'package:dtsretail_app/features/stock_pick/data/models/stock_pick_line_dto.dart';
import 'package:dtsretail_app/features/stock_pick/data/mappers/stock_pick_mapper.dart';
import 'package:dtsretail_app/features/stock_pick/domain/entities/stock_pick_line.dart';

void main() {
  test('StockPickDto.toDomain maps header and line items', () {
    final dto = StockPickDto(
      companyId: 'BAS',
      branchId: 'BAS1',
      stockPickId: 'IP0001',
      type: 'PDA',
      stockPickDate: '2026-07-24',
      status: 'OPEN',
      whseCode: 'BBPOS',
      totalItems: 1,
      totalQty: 10.0,
      totalNettPrice: 299.0,
      totalNettCost: 130.8,
      dateUpdated: '2026-07-24T10:00:00',
      details: [
        StockPickLineDto(
          productCode: '2007786553',
          prodType: 'BOOK',
          productTitle: 'Test Product',
          priceWgst: 29.9,
          unitCost: 13.08,
          qty: 10.0,
        ),
      ],
    );

    final domain = dto.toDomain();

    expect(domain.stockPickId, 'IP0001');
    expect(domain.isOpen, isTrue);
    expect(domain.lines, hasLength(1));
    expect(domain.lines.first.productTitle, 'Test Product');
  });

  test('stockPickToCreateDto builds a create-ready DTO with PDA type and OPEN status', () {
    final dto = stockPickToCreateDto(
      companyId: 'BAS',
      branchId: 'BAS1',
      whseCode: 'BBPOS',
      lines: const [
        StockPickLine(
          productCode: '2007786553',
          productTypeCode: 'BOOK',
          productTitle: 'Test Product',
          priceWithGst: 29.9,
          cost: 13.08,
          qty: 10,
        ),
      ],
    );

    expect(dto.type, 'PDA');
    expect(dto.status, 'OPEN');
    expect(dto.details, hasLength(1));
    expect(dto.details!.first.productCode, '2007786553');
  });

  test('StockPickDto.fromJson tolerates a null whseCode from the real backend and maps it to empty string', () {
    final json = {
      'companyId': 'BAS', 'branchId': 'BAS1', 'stockPickId': 'IP0004',
      'type': null, 'stockPickDate': null, 'status': 'APPROVED',
      'whseCode': null, 'totalItems': 34, 'totalQty': 101.0,
      'totalNettPrice': 6269.1, 'totalNettCost': 2846.15,
      'dateUpdated': '2026-04-11T06:24:55', 'details': null,
    };

    final domain = StockPickDto.fromJson(json).toDomain();

    expect(domain.whseCode, '');
    expect(domain.stockPickId, 'IP0004');
    expect(domain.isOpen, isFalse);
  });

  StockPickLine line(String code, {double qty = 1}) => StockPickLine(
    productCode: code,
    productTypeCode: 'BOOK',
    productTitle: code,
    priceWithGst: 10.9,
    priceWithoutGst: 10,
    cost: 5,
    qty: qty,
  );
  StockPickLineDto stored(int lineNo, String code) =>
      StockPickLineDto(lineNo: lineNo, productCode: code, prodType: 'BOOK', qty: 1);

  test('every line of a new pick is sent as a new line, with the price the server stores', () {
    final dto = stockPickToCreateDto(companyId: 'BAS', branchId: 'BAS1', whseCode: 'W', lines: [line('A'), line('B')]);
    final json = dto.details!.map((detail) => detail.toJson()).toList();

    expect(json.map((detail) => detail['lineNo']), [0, 0]);
    expect(json.first['priceWogst'], 10);
  });

  test('a stored line takes its GST price and barcode from the product', () {
    final domain = StockPickLineDto.fromJson({
      'lineNo': 4, 'productCode': 'A', 'prodType': 'BOOK', 'qty': 2, 'priceWgst': 10, 'priceWogst': 10,
      'prodInfoDto': {'barcode': '978', 'priceWgst': 10.9},
    }).toDomain();

    expect(domain.priceWithGst, 10.9);
    expect(domain.priceWithoutGst, 10);
    expect(domain.barcode, '978');
  });

  group('matchStoredLines', () {
    test('keeps the number of a product and numbers added ones as new', () {
      final match = matchStoredLines([line('B'), line('A'), line('C')], [stored(1, 'A'), stored(2, 'B')]);
      expect(match.lineNos, [2, 1, 0]);
      expect(match.removed, isEmpty);
    });

    test('returns removed lines to delete', () {
      final match = matchStoredLines([line('B')], [stored(1, 'A'), stored(2, 'B')]);
      expect(match.lineNos, [2]);
      expect(match.removed.map((dto) => dto.productCode), ['A']);
    });

    test('an added line takes over a removed one, so a stored line always stays', () {
      final match = matchStoredLines([line('C')], [stored(1, 'A'), stored(2, 'B')]);
      expect(match.lineNos, [1]);
      expect(match.removed.map((dto) => dto.productCode), ['B']);
    });
  });
}
