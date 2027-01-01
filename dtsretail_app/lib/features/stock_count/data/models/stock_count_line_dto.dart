import 'package:json_annotation/json_annotation.dart';

part 'stock_count_line_dto.g.dart';

@JsonSerializable()
class StockCountShelfDto {
  StockCountShelfDto({required this.shelfId, required this.quantity});

  final String shelfId;
  final double quantity;

  factory StockCountShelfDto.fromJson(Map<String, dynamic> json) => _$StockCountShelfDtoFromJson(json);
  Map<String, dynamic> toJson() => _$StockCountShelfDtoToJson(this);
}

@JsonSerializable(explicitToJson: true)
class StockCountLineDto {
  StockCountLineDto({
    required this.productCode,
    required this.productTypeCode,
    this.productTitle,
    this.productPriceWgst,
    this.productCost,
    required this.countQty,
    this.compQty,
    this.varQty,
    this.productBarcode,
    this.shelves,
  });

  final String productCode;
  final String productTypeCode;
  final String? productTitle;
  final double? productPriceWgst;
  final double? productCost;
  final double countQty;
  final double? compQty;
  final double? varQty;

  /// Left out when there are none: the server then keeps its shelves only if
  /// they still add up to [countQty].
  @JsonKey(includeIfNull: false)
  final List<StockCountShelfDto>? shelves;

  /// Filled by the server from the product, never stored.
  @JsonKey(includeToJson: false)
  final String? productBarcode;

  factory StockCountLineDto.fromJson(Map<String, dynamic> json) => _$StockCountLineDtoFromJson(json);
  Map<String, dynamic> toJson() => _$StockCountLineDtoToJson(this);
}
