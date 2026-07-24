import 'package:json_annotation/json_annotation.dart';

part 'stock_pick_line_dto.g.dart';

@JsonSerializable()
class StockPickLineDto {
  StockPickLineDto({
    required this.productCode,
    required this.prodType,
    this.productTitle,
    this.priceWgst,
    this.unitCost,
    required this.qty,
  });

  final String productCode;
  final String prodType;
  final String? productTitle;
  final double? priceWgst;
  final double? unitCost;
  final double qty;

  factory StockPickLineDto.fromJson(Map<String, dynamic> json) => _$StockPickLineDtoFromJson(json);
  Map<String, dynamic> toJson() => _$StockPickLineDtoToJson(this);
}
