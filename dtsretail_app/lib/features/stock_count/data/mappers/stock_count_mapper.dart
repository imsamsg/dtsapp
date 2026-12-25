import '../models/stock_count_dto.dart';
import '../models/stock_count_line_dto.dart';
import '../../domain/entities/stock_count.dart';
import '../../domain/entities/stock_count_line.dart';

extension StockCountLineDtoMapper on StockCountLineDto {
  StockCountLine toDomain() {
    return StockCountLine(
      productCode: productCode,
      productTypeCode: productTypeCode,
      productTitle: productTitle ?? '',
      priceWithGst: productPriceWgst ?? 0,
      cost: productCost ?? 0,
      countQty: countQty,
      compQty: compQty,
    );
  }

  static StockCountLineDto fromDomain(StockCountLine line) {
    return StockCountLineDto(
      productCode: line.productCode,
      productTypeCode: line.productTypeCode,
      productTitle: line.productTitle,
      productPriceWgst: line.priceWithGst,
      productCost: line.cost,
      countQty: line.countQty,
      compQty: line.compQty,
      varQty: line.variance,
    );
  }
}

extension StockCountDtoMapper on StockCountDto {
  StockCount toDomain() {
    return StockCount(
      companyId: companyId,
      branchId: branchId,
      stockcntId: stockcntId ?? '',
      cntType: cntType,
      status: status,
      stockcntDate: stockcntDate ?? '',
      whseCode: whseCode,
      totalItems: totalItems ?? (details?.length ?? 0),
      totalCountQty: totalCountQty ?? 0,
      totalVarQty: totalVarQty ?? 0,
      dateUpdated: dateUpdated ?? '',
      lines: (details ?? const []).map((d) => d.toDomain()).toList(),
    );
  }
}

extension StockCountSearchResponseDtoMapper on StockCountSearchResponseDto {
  StockCountSearchResult toDomain() {
    return StockCountSearchResult(
      items: content.map((dto) => dto.toDomain()).toList(),
      totalElements: totalElements,
      totalPages: totalPages,
    );
  }
}

StockCountDto stockCountToCreateDto({
  required String companyId,
  required String branchId,
  required String cntType,
  required String whseCode,
  required List<StockCountLine> lines,
}) {
  return StockCountDto(
    companyId: companyId,
    branchId: branchId,
    cntType: cntType,
    status: 'OPEN',
    whseCode: whseCode,
    details: lines.map(StockCountLineDtoMapper.fromDomain).toList(),
  );
}
