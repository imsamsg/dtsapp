import 'package:intl/intl.dart';
import '../models/stock_count_dto.dart';
import '../models/stock_count_line_dto.dart';
import '../../domain/entities/stock_count.dart';
import '../../domain/entities/stock_count_line.dart';

extension StockCountLineDtoMapper on StockCountLineDto {
  StockCountLine toDomain() {
    final onShelves = [
      for (final shelf in shelves ?? const <StockCountShelfDto>[])
        CountShelf(shelfId: shelf.shelfId, quantity: shelf.quantity),
    ];
    return StockCountLine(
      productCode: productCode,
      productTypeCode: productTypeCode,
      productTitle: productTitle ?? '',
      priceWithGst: productPriceWgst ?? 0,
      cost: productCost ?? 0,
      countQty: onShelves.isEmpty ? countQty : onShelves.fold<double>(0, (sum, s) => sum + s.quantity),
      compQty: compQty,
      barcode: productBarcode ?? '',
      shelves: onShelves,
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
      shelves: line.shelves.isEmpty
          ? null
          : [for (final s in line.shelves) StockCountShelfDto(shelfId: s.shelfId, quantity: s.quantity)],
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

/// [stockcntDate] and [createdBy] are for a new count, [updatedBy] for an
/// existing one, whose date the server keeps.
StockCountDto stockCountToCreateDto({
  required String companyId,
  required String branchId,
  required String cntType,
  required String whseCode,
  required List<StockCountLine> lines,
  DateTime? stockcntDate,
  String? createdBy,
  String? updatedBy,
}) {
  return StockCountDto(
    companyId: companyId,
    branchId: branchId,
    cntType: cntType,
    status: 'OPEN',
    whseCode: whseCode,
    stockcntDate: stockcntDate == null ? null : DateFormat('yyyy-MM-dd').format(stockcntDate),
    createdBy: createdBy,
    updatedBy: updatedBy,
    details: lines.map(StockCountLineDtoMapper.fromDomain).toList(),
  );
}
