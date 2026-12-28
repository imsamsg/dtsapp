// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'stock_pick_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

StockPickDto _$StockPickDtoFromJson(Map<String, dynamic> json) => StockPickDto(
  companyId: json['companyId'] as String,
  branchId: json['branchId'] as String,
  stockPickId: json['stockPickId'] as String?,
  type: json['type'] as String?,
  stockPickDate: json['stockPickDate'] as String?,
  status: json['status'] as String,
  whseCode: json['whseCode'] as String?,
  totalItems: (json['totalItems'] as num?)?.toInt(),
  totalQty: (json['totalQty'] as num?)?.toDouble(),
  totalNettPrice: (json['totalNettPrice'] as num?)?.toDouble(),
  totalNettCost: (json['totalNettCost'] as num?)?.toDouble(),
  dateUpdated: json['dateUpdated'] as String?,
  details: (json['details'] as List<dynamic>?)
      ?.map((e) => StockPickLineDto.fromJson(e as Map<String, dynamic>))
      .toList(),
);

Map<String, dynamic> _$StockPickDtoToJson(StockPickDto instance) =>
    <String, dynamic>{
      'companyId': instance.companyId,
      'branchId': instance.branchId,
      'stockPickId': instance.stockPickId,
      'type': instance.type,
      'stockPickDate': instance.stockPickDate,
      'status': instance.status,
      'whseCode': instance.whseCode,
      'totalItems': instance.totalItems,
      'totalQty': instance.totalQty,
      'totalNettPrice': instance.totalNettPrice,
      'totalNettCost': instance.totalNettCost,
      'dateUpdated': instance.dateUpdated,
      'details': instance.details,
    };

StockPickSearchResponseDto _$StockPickSearchResponseDtoFromJson(
  Map<String, dynamic> json,
) => StockPickSearchResponseDto(
  content: (json['content'] as List<dynamic>)
      .map((e) => StockPickDto.fromJson(e as Map<String, dynamic>))
      .toList(),
  totalElements: (json['totalElements'] as num).toInt(),
  totalPages: (json['totalPages'] as num).toInt(),
);

Map<String, dynamic> _$StockPickSearchResponseDtoToJson(
  StockPickSearchResponseDto instance,
) => <String, dynamic>{
  'content': instance.content,
  'totalElements': instance.totalElements,
  'totalPages': instance.totalPages,
};
