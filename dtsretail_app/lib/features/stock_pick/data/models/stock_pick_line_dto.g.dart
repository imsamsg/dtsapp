// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'stock_pick_line_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

StockPickLineDto _$StockPickLineDtoFromJson(Map<String, dynamic> json) =>
    StockPickLineDto(
      lineNo: (json['lineNo'] as num?)?.toInt(),
      productCode: json['productCode'] as String,
      prodType: json['prodType'] as String,
      productTitle: json['productTitle'] as String?,
      priceWgst: (json['priceWgst'] as num?)?.toDouble(),
      priceWogst: (json['priceWogst'] as num?)?.toDouble(),
      unitCost: (json['unitCost'] as num?)?.toDouble(),
      qty: (json['qty'] as num).toDouble(),
      prodInfoDto: json['prodInfoDto'] == null
          ? null
          : StockPickProductDto.fromJson(
              json['prodInfoDto'] as Map<String, dynamic>,
            ),
    );

Map<String, dynamic> _$StockPickLineDtoToJson(StockPickLineDto instance) =>
    <String, dynamic>{
      'lineNo': instance.lineNo,
      'productCode': instance.productCode,
      'prodType': instance.prodType,
      'productTitle': instance.productTitle,
      'priceWgst': instance.priceWgst,
      'priceWogst': instance.priceWogst,
      'unitCost': instance.unitCost,
      'qty': instance.qty,
    };

StockPickProductDto _$StockPickProductDtoFromJson(Map<String, dynamic> json) =>
    StockPickProductDto(
      barcode: json['barcode'] as String?,
      priceWgst: (json['priceWgst'] as num?)?.toDouble(),
    );
