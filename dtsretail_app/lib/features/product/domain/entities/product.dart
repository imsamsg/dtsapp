enum ProductStatus { active, inactive, discontinued }

enum StockLevel { inStock, lowStock, outOfStock }

class Product {
  const Product({
    required this.companyId,
    required this.productTypeCode,
    required this.productCode,
    required this.productBarcode,
    required this.productTitle,
    required this.productBrand,
    required this.isEnabled,
    required this.isDiscontinued,
    required this.priceWithGst,
    required this.priceWithoutGst,
    required this.cost,
    required this.uom,
    required this.qtyOnHand,
    this.imageUrl,
    this.reorderLevel,
    this.categoryCode = '',
    this.author = '',
    this.isbn13 = '',
    this.languageCode = '',
    this.bindingCode = '',
    this.publicationPrice = 0,
    this.publicationCurrency = '',
    this.publicationDate = '',
    this.publishedOn,
    this.pages = 0,
    this.weight = 0,
    this.length = 0,
    this.width = 0,
    this.height = 0,
    this.isNettPrice = false,
    this.isOnPromo = false,
    this.isTaxable = true,
  });

  final String companyId;
  final String productTypeCode;
  final String productCode;
  final String productBarcode;
  final String productTitle;
  final String productBrand;
  final bool isEnabled;
  final bool isDiscontinued;
  final double priceWithGst;
  final double priceWithoutGst;
  final double cost;
  final String uom;
  final double qtyOnHand;
  final String? imageUrl;
  final double? reorderLevel;
  final String categoryCode;
  final String author;
  final String isbn13;
  final String languageCode;
  final String bindingCode;
  final double publicationPrice;
  final String publicationCurrency;

  /// As precise as the catalogue has it: a full date, a month or only a year.
  final String publicationDate;

  /// Set only when the catalogue has the full date.
  final DateTime? publishedOn;
  final int pages;

  /// Kilograms.
  final double weight;

  /// Centimetres.
  final double length;
  final double width;
  final double height;

  /// Sold at its price as it is: no discount applies.
  final bool isNettPrice;

  /// On a promotion (product.prodPromoYN).
  final bool isOnPromo;

  /// False when the product is sold without GST.
  final bool isTaxable;

  /// Stable per-product identity for [Hero] transitions between the grid
  /// card and the detail page.
  String get heroTag => 'product-image-$companyId-$productTypeCode-$productCode';

  ProductStatus get status {
    if (isDiscontinued) return ProductStatus.discontinued;
    if (!isEnabled) return ProductStatus.inactive;
    return ProductStatus.active;
  }

  StockLevel get stockLevel => stockLevelFor(qtyOnHand);

  /// Availability when [qty] is the stock across all warehouses.
  StockLevel stockLevelFor(double qty) {
    if (qty <= 0) return StockLevel.outOfStock;
    if (reorderLevel != null && qty <= reorderLevel!) return StockLevel.lowStock;
    return StockLevel.inStock;
  }
}

class ProductSearchResult {
  const ProductSearchResult({required this.items, required this.totalElements, required this.totalPages});

  final List<Product> items;
  final int totalElements;
  final int totalPages;
}
