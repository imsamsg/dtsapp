import '../models/stock_pick_dto.dart';
import '../models/stock_pick_line_dto.dart';
import '../../domain/entities/stock_pick.dart';
import '../../domain/entities/stock_pick_line.dart';

extension StockPickLineDtoMapper on StockPickLineDto {
  StockPickLine toDomain() {
    return StockPickLine(
      productCode: productCode,
      productTypeCode: prodType,
      productTitle: productTitle ?? '',
      priceWithGst: priceWgst ?? 0,
      cost: unitCost ?? 0,
      qty: qty,
    );
  }

  static StockPickLineDto fromDomain(StockPickLine line) {
    return StockPickLineDto(
      productCode: line.productCode,
      prodType: line.productTypeCode,
      productTitle: line.productTitle,
      priceWgst: line.priceWithGst,
      unitCost: line.cost,
      qty: line.qty,
    );
  }
}

extension StockPickDtoMapper on StockPickDto {
  StockPick toDomain() {
    return StockPick(
      companyId: companyId,
      branchId: branchId,
      stockPickId: stockPickId ?? '',
      status: status,
      whseCode: whseCode ?? '',
      stockPickDate: stockPickDate ?? '',
      totalItems: totalItems ?? (details?.length ?? 0),
      totalQty: totalQty ?? 0,
      totalNettPrice: totalNettPrice ?? 0,
      totalNettCost: totalNettCost ?? 0,
      dateUpdated: dateUpdated ?? '',
      lines: (details ?? const []).map((d) => d.toDomain()).toList(),
    );
  }
}

extension StockPickSearchResponseDtoMapper on StockPickSearchResponseDto {
  StockPickSearchResult toDomain() {
    return StockPickSearchResult(
      items: content.map((dto) => dto.toDomain()).toList(),
      totalElements: totalElements,
      totalPages: totalPages,
    );
  }
}

StockPickDto stockPickToCreateDto({
  required String companyId,
  required String branchId,
  required String whseCode,
  required List<StockPickLine> lines,
}) {
  return StockPickDto(
    companyId: companyId,
    branchId: branchId,
    type: 'PDA',
    status: 'OPEN',
    whseCode: whseCode,
    details: lines.map(StockPickLineDtoMapper.fromDomain).toList(),
  );
}
