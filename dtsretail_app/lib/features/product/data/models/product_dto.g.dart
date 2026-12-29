// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'product_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ProductDto _$ProductDtoFromJson(Map<String, dynamic> json) => ProductDto(
  companyId: json['companyId'] as String,
  productTypeCode: json['productTypeCode'] as String,
  productCode: json['productCode'] as String,
  productBarcode: json['productBarcode'] as String?,
  productTitle: json['productTitle'] as String?,
  productBrand: json['productBrand'] as String?,
  enableyn: json['enableyn'] as bool?,
  discontinueYN: json['discountinueYN'] as bool?,
  productPriceWgst: (json['productPriceWgst'] as num?)?.toDouble(),
  productPriceWogst: (json['productPriceWogst'] as num?)?.toDouble(),
  productCost: (json['productCost'] as num?)?.toDouble(),
  productUOM: json['productUOM'] as String?,
  prodTotQtyOnHand: (json['prodTotQtyOnHand'] as num?)?.toDouble(),
  prodImage: json['prodImage'] as String?,
  productReorderLevel: (json['productReorderLevel'] as num?)?.toDouble(),
  productSafetyStock: (json['productSafetyStock'] as num?)?.toDouble(),
  prdsubcategorycode1: json['prdsubcategorycode1'] as String?,
  productAuthor: json['productAuthor'] as String?,
  productIsbn13: json['productIsbn13'] as String?,
  languageCode: json['languageCode'] as String?,
  bindingCode: json['bindingCode'] as String?,
  productOriginPrice: (json['productOriginPrice'] as num?)?.toDouble(),
  productOriginCurr: json['productOriginCurr'] as String?,
  productPubDate: json['productPubDate'] as String?,
  publishMonth: (json['publishMonth'] as num?)?.toInt(),
  publishYear: (json['publishYear'] as num?)?.toInt(),
  pages: (json['pages'] as num?)?.toInt(),
  productWeight: (json['productWeight'] as num?)?.toDouble(),
  productDimLength: (json['productDimLength'] as num?)?.toDouble(),
  productDimWidth: (json['productDimWidth'] as num?)?.toDouble(),
  productDimHeight: (json['productDimHeight'] as num?)?.toDouble(),
  productPriceNettYN: json['productPriceNettYN'] as bool?,
  prodPromoYN: json['prodPromoYN'] as bool?,
  gstYN: json['gstYN'] as bool?,
);

Map<String, dynamic> _$ProductDtoToJson(ProductDto instance) =>
    <String, dynamic>{
      'companyId': instance.companyId,
      'productTypeCode': instance.productTypeCode,
      'productCode': instance.productCode,
      'productBarcode': instance.productBarcode,
      'productTitle': instance.productTitle,
      'productBrand': instance.productBrand,
      'enableyn': instance.enableyn,
      'discountinueYN': instance.discontinueYN,
      'productPriceWgst': instance.productPriceWgst,
      'productPriceWogst': instance.productPriceWogst,
      'productCost': instance.productCost,
      'productUOM': instance.productUOM,
      'prodTotQtyOnHand': instance.prodTotQtyOnHand,
      'prodImage': instance.prodImage,
      'productReorderLevel': instance.productReorderLevel,
      'productSafetyStock': instance.productSafetyStock,
      'prdsubcategorycode1': instance.prdsubcategorycode1,
      'productAuthor': instance.productAuthor,
      'productIsbn13': instance.productIsbn13,
      'languageCode': instance.languageCode,
      'bindingCode': instance.bindingCode,
      'productOriginPrice': instance.productOriginPrice,
      'productOriginCurr': instance.productOriginCurr,
      'productPubDate': instance.productPubDate,
      'publishMonth': instance.publishMonth,
      'publishYear': instance.publishYear,
      'pages': instance.pages,
      'productWeight': instance.productWeight,
      'productDimLength': instance.productDimLength,
      'productDimWidth': instance.productDimWidth,
      'productDimHeight': instance.productDimHeight,
      'productPriceNettYN': instance.productPriceNettYN,
      'prodPromoYN': instance.prodPromoYN,
      'gstYN': instance.gstYN,
    };

ProductSearchResponseDto _$ProductSearchResponseDtoFromJson(
  Map<String, dynamic> json,
) => ProductSearchResponseDto(
  content: (json['content'] as List<dynamic>)
      .map((e) => ProductDto.fromJson(e as Map<String, dynamic>))
      .toList(),
  totalElements: (json['totalElements'] as num).toInt(),
  totalPages: (json['totalPages'] as num).toInt(),
);

Map<String, dynamic> _$ProductSearchResponseDtoToJson(
  ProductSearchResponseDto instance,
) => <String, dynamic>{
  'content': instance.content,
  'totalElements': instance.totalElements,
  'totalPages': instance.totalPages,
};
