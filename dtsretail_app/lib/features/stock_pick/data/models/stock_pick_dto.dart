import 'package:json_annotation/json_annotation.dart';
import 'stock_pick_line_dto.dart';

part 'stock_pick_dto.g.dart';

@JsonSerializable()
class StockPickDto {
  StockPickDto({
    required this.companyId,
    required this.branchId,
    this.stockPickId,
    this.type,
    this.stockPickDate,
    required this.status,
    required this.whseCode,
    this.totalItems,
    this.totalQty,
    this.totalNettPrice,
    this.totalNettCost,
    this.dateUpdated,
    this.details,
  });

  final String companyId;
  final String branchId;
  final String? stockPickId;
  final String? type;
  final String? stockPickDate;
  final String status;
  final String whseCode;
  final int? totalItems;
  final double? totalQty;
  final double? totalNettPrice;
  final double? totalNettCost;
  final String? dateUpdated;
  final List<StockPickLineDto>? details;

  factory StockPickDto.fromJson(Map<String, dynamic> json) => _$StockPickDtoFromJson(json);
  Map<String, dynamic> toJson() => _$StockPickDtoToJson(this);
}

@JsonSerializable()
class StockPickSearchResponseDto {
  StockPickSearchResponseDto({required this.content, required this.totalElements, required this.totalPages});

  final List<StockPickDto> content;
  final int totalElements;
  final int totalPages;

  factory StockPickSearchResponseDto.fromJson(Map<String, dynamic> json) => _$StockPickSearchResponseDtoFromJson(json);
}
