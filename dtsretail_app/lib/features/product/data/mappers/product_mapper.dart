import 'package:intl/intl.dart';
import '../models/product_dto.dart';
import '../../domain/entities/product.dart';

extension ProductDtoMapper on ProductDto {
  Product toDomain() {
    return Product(
      companyId: companyId,
      productTypeCode: productTypeCode,
      productCode: productCode,
      productBarcode: productBarcode ?? '',
      productTitle: productTitle ?? '',
      productBrand: productBrand ?? '',
      isEnabled: enableyn ?? true,
      isDiscontinued: discontinueYN ?? false,
      priceWithGst: productPriceWgst ?? 0,
      priceWithoutGst: productPriceWogst ?? 0,
      cost: productCost ?? 0,
      uom: productUOM ?? '',
      qtyOnHand: prodTotQtyOnHand ?? 0,
      imageUrl: (prodImage != null && prodImage!.isNotEmpty) ? prodImage : null,
      reorderLevel: productReorderLevel ?? productSafetyStock,
      categoryCode: prdsubcategorycode1 ?? '',
      author: productAuthor ?? '',
      isbn13: productIsbn13 ?? '',
      languageCode: languageCode ?? '',
      bindingCode: bindingCode ?? '',
      publicationPrice: productOriginPrice ?? 0,
      publicationCurrency: productOriginCurr ?? '',
      publicationDate: _publicationDate,
      publishedOn: DateTime.tryParse(productPubDate ?? ''),
      pages: pages ?? 0,
      weight: productWeight ?? 0,
      length: productDimLength ?? 0,
      width: productDimWidth ?? 0,
      height: productDimHeight ?? 0,
      isNettPrice: productPriceNettYN ?? false,
      isOnPromo: prodPromoYN ?? false,
      isTaxable: gstYN ?? true,
    );
  }

  String get _publicationDate {
    final date = DateTime.tryParse(productPubDate ?? '');
    if (date != null) return DateFormat('d MMM yyyy').format(date);
    final year = publishYear ?? 0;
    final month = publishMonth ?? 0;
    if (year <= 0) return '';
    return month >= 1 && month <= 12 ? DateFormat('MMM yyyy').format(DateTime(year, month)) : '$year';
  }
}

extension ProductSearchResponseDtoMapper on ProductSearchResponseDto {
  ProductSearchResult toDomain() {
    return ProductSearchResult(
      items: content.map((dto) => dto.toDomain()).toList(),
      totalElements: totalElements,
      totalPages: totalPages,
    );
  }
}
