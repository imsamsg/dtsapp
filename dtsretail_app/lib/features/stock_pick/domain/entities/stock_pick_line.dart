class StockPickLine {
  const StockPickLine({
    required this.productCode,
    required this.productTypeCode,
    required this.productTitle,
    required this.priceWithGst,
    required this.cost,
    required this.qty,
    this.priceWithoutGst,
    this.barcode = '',
    this.imageUrl,
  });

  final String productCode;
  final String productTypeCode;
  final String productTitle;
  final double priceWithGst;
  final double cost;
  final double qty;

  /// The unit price the server stores. Null on lines saved without one.
  final double? priceWithoutGst;
  final String barcode;

  /// Known only for items added on this device; the server does not send it.
  final String? imageUrl;

  double get total => priceWithGst * qty;

  bool isProduct(String typeCode, String code) => productTypeCode == typeCode && productCode == code;

  StockPickLine withImage(String? url) => StockPickLine(
    productCode: productCode,
    productTypeCode: productTypeCode,
    productTitle: productTitle,
    priceWithGst: priceWithGst,
    cost: cost,
    qty: qty,
    priceWithoutGst: priceWithoutGst,
    barcode: barcode,
    imageUrl: url,
  );

  StockPickLine withQty(double qty) => StockPickLine(
    productCode: productCode,
    productTypeCode: productTypeCode,
    productTitle: productTitle,
    priceWithGst: priceWithGst,
    cost: cost,
    qty: qty,
    priceWithoutGst: priceWithoutGst,
    barcode: barcode,
    imageUrl: imageUrl,
  );
}
