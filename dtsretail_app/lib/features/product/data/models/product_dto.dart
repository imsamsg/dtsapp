import 'package:json_annotation/json_annotation.dart';

part 'product_dto.g.dart';

@JsonSerializable(fieldRename: FieldRename.none)
class ProductDto {
  ProductDto({
    required this.companyId,
    required this.productTypeCode,
    required this.productCode,
    this.productBarcode,
    this.productTitle,
    this.productBrand,
    this.enableyn,
    this.discontinueYN,
    this.productPriceWgst,
    this.productPriceWogst,
    this.productCost,
    this.productUOM,
    this.prodTotQtyOnHand,
    this.prodImage,
    this.productReorderLevel,
    this.productSafetyStock,
    this.prdsubcategorycode1,
    this.productAuthor,
    this.productIsbn13,
    this.languageCode,
    this.bindingCode,
    this.productOriginPrice,
    this.productOriginCurr,
    this.productPubDate,
    this.publishMonth,
    this.publishYear,
    this.pages,
    this.productWeight,
    this.productDimLength,
    this.productDimWidth,
    this.productDimHeight,
    this.productPriceNettYN,
    this.prodPromoYN,
    this.gstYN,
  });

  final String companyId;
  final String productTypeCode;
  final String productCode;
  final String? productBarcode;
  final String? productTitle;
  final String? productBrand;
  final bool? enableyn;
  // The server spells it this way.
  @JsonKey(name: 'discountinueYN')
  final bool? discontinueYN;
  final double? productPriceWgst;
  final double? productPriceWogst;
  final double? productCost;
  final String? productUOM;
  final double? prodTotQtyOnHand;
  final String? prodImage;
  final double? productReorderLevel;
  final double? productSafetyStock;
  final String? prdsubcategorycode1;
  final String? productAuthor;
  final String? productIsbn13;
  final String? languageCode;
  final String? bindingCode;
  final double? productOriginPrice;
  final String? productOriginCurr;
  final String? productPubDate;
  final int? publishMonth;
  final int? publishYear;
  final int? pages;
  final double? productWeight;
  final double? productDimLength;
  final double? productDimWidth;
  final double? productDimHeight;
  final bool? productPriceNettYN;

  /// On a promotion. Older servers do not send it.
  final bool? prodPromoYN;
  final bool? gstYN;

  factory ProductDto.fromJson(Map<String, dynamic> json) => _$ProductDtoFromJson(json);
}

@JsonSerializable()
class ProductSearchResponseDto {
  ProductSearchResponseDto({
    required this.content,
    required this.totalElements,
    required this.totalPages,
  });

  final List<ProductDto> content;
  final int totalElements;
  final int totalPages;

  factory ProductSearchResponseDto.fromJson(Map<String, dynamic> json) => _$ProductSearchResponseDtoFromJson(json);
}
