// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'stock_count_line_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

StockCountShelfDto _$StockCountShelfDtoFromJson(Map<String, dynamic> json) =>
    StockCountShelfDto(
      shelfId: json['shelfId'] as String,
      quantity: (json['quantity'] as num).toDouble(),
    );

Map<String, dynamic> _$StockCountShelfDtoToJson(StockCountShelfDto instance) =>
    <String, dynamic>{
      'shelfId': instance.shelfId,
      'quantity': instance.quantity,
    };

StockCountLineDto _$StockCountLineDtoFromJson(Map<String, dynamic> json) =>
    StockCountLineDto(
      productCode: json['productCode'] as String,
      productTypeCode: json['productTypeCode'] as String,
      productTitle: json['productTitle'] as String?,
      productPriceWgst: (json['productPriceWgst'] as num?)?.toDouble(),
      productCost: (json['productCost'] as num?)?.toDouble(),
      countQty: (json['countQty'] as num).toDouble(),
      compQty: (json['compQty'] as num?)?.toDouble(),
      varQty: (json['varQty'] as num?)?.toDouble(),
      productBarcode: json['productBarcode'] as String?,
      shelves: (json['shelves'] as List<dynamic>?)
          ?.map((e) => StockCountShelfDto.fromJson(e as Map<String, dynamic>))
          .toList(),
    );

Map<String, dynamic> _$StockCountLineDtoToJson(StockCountLineDto instance) =>
    <String, dynamic>{
      'productCode': instance.productCode,
      'productTypeCode': instance.productTypeCode,
      'productTitle': instance.productTitle,
      'productPriceWgst': instance.productPriceWgst,
      'productCost': instance.productCost,
      'countQty': instance.countQty,
      'compQty': instance.compQty,
      'varQty': instance.varQty,
      if (instance.shelves?.map((e) => e.toJson()).toList() case final value?)
        'shelves': value,
    };
