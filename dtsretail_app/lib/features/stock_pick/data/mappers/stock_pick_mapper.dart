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
      priceWithGst: prodInfoDto?.priceWgst ?? priceWgst ?? 0,
      priceWithoutGst: priceWogst,
      barcode: prodInfoDto?.barcode ?? '',
      cost: unitCost ?? 0,
      qty: qty,
    );
  }

  static StockPickLineDto fromDomain(StockPickLine line, {int lineNo = StockPickLineDto.newLine}) {
    return StockPickLineDto(
      lineNo: lineNo,
      productCode: line.productCode,
      prodType: line.productTypeCode,
      productTitle: line.productTitle,
      priceWgst: line.priceWithGst,
      priceWogst: line.priceWithoutGst,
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

/// [lineNos] gives the stored line each of [lines] overwrites. Without it every
/// line is new.
StockPickDto stockPickToCreateDto({
  required String companyId,
  required String branchId,
  required String whseCode,
  required List<StockPickLine> lines,
  List<int>? lineNos,
}) {
  return StockPickDto(
    companyId: companyId,
    branchId: branchId,
    type: 'PDA',
    status: 'OPEN',
    whseCode: whseCode,
    details: [
      for (final (index, line) in lines.indexed)
        StockPickLineDtoMapper.fromDomain(line, lineNo: lineNos?[index] ?? StockPickLineDto.newLine),
    ],
  );
}

/// Matches the lines on screen to the stored ones. A line keeps the number of
/// its own product, then a new line takes over a removed one, and what is left
/// is [removed] and has to be deleted.
({List<int> lineNos, List<StockPickLineDto> removed}) matchStoredLines(
  List<StockPickLine> lines,
  List<StockPickLineDto> stored,
) {
  final free = [...stored];
  final lineNos = List<int?>.filled(lines.length, null);
  for (final (index, line) in lines.indexed) {
    // From the end: the server deletes the first line of a product.
    final match = free.lastIndexWhere((dto) => line.isProduct(dto.prodType, dto.productCode));
    if (match != -1) lineNos[index] = free.removeAt(match).lineNo;
  }
  for (var index = 0; index < lines.length; index++) {
    lineNos[index] ??= free.isEmpty ? StockPickLineDto.newLine : free.removeAt(0).lineNo;
  }
  return (lineNos: [for (final lineNo in lineNos) lineNo ?? StockPickLineDto.newLine], removed: free);
}
