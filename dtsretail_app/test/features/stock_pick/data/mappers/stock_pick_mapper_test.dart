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
}
