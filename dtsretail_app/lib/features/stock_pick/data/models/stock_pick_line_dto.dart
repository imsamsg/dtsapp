import 'package:json_annotation/json_annotation.dart';

part 'stock_pick_line_dto.g.dart';

@JsonSerializable()
class StockPickLineDto {
  StockPickLineDto({
    this.lineNo,
    required this.productCode,
    required this.prodType,
    this.productTitle,
    this.priceWgst,
    this.priceWogst,
    this.unitCost,
    required this.qty,
    this.prodInfoDto,
  });

  /// Asks the server to give the line the next free number.
  static const newLine = 0;

  /// The server treats a missing number as line 1, so always send one.
  final int? lineNo;
  final String productCode;
  final String prodType;
  final String? productTitle;

  /// Not stored. The server fills it with the price without GST.
  final double? priceWgst;
  final double? priceWogst;
  final double? unitCost;
  final double qty;

  @JsonKey(includeToJson: false)
  final StockPickProductDto? prodInfoDto;

  factory StockPickLineDto.fromJson(Map<String, dynamic> json) => _$StockPickLineDtoFromJson(json);
  Map<String, dynamic> toJson() => _$StockPickLineDtoToJson(this);
}

/// The product behind a line, as it is now.
@JsonSerializable(createToJson: false)
class StockPickProductDto {
  StockPickProductDto({this.barcode, this.priceWgst});

  final String? barcode;
  final double? priceWgst;

  factory StockPickProductDto.fromJson(Map<String, dynamic> json) => _$StockPickProductDtoFromJson(json);
}
