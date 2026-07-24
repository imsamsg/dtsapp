// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'stock_pick_line_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

StockPickLineDto _$StockPickLineDtoFromJson(Map<String, dynamic> json) =>
    StockPickLineDto(
      productCode: json['productCode'] as String,
      prodType: json['prodType'] as String,
      productTitle: json['productTitle'] as String?,
      priceWgst: (json['priceWgst'] as num?)?.toDouble(),
      unitCost: (json['unitCost'] as num?)?.toDouble(),
      qty: (json['qty'] as num).toDouble(),
    );

Map<String, dynamic> _$StockPickLineDtoToJson(StockPickLineDto instance) =>
    <String, dynamic>{
      'productCode': instance.productCode,
      'prodType': instance.prodType,
      'productTitle': instance.productTitle,
      'priceWgst': instance.priceWgst,
      'unitCost': instance.unitCost,
      'qty': instance.qty,
    };
