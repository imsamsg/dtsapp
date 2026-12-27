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

  double get total => priceWithGst * qty;

  bool isProduct(String typeCode, String code) => productTypeCode == typeCode && productCode == code;

  StockPickLine withQty(double qty) => StockPickLine(
    productCode: productCode,
    productTypeCode: productTypeCode,
    productTitle: productTitle,
    priceWithGst: priceWithGst,
    cost: cost,
    qty: qty,
    priceWithoutGst: priceWithoutGst,
    barcode: barcode,
  );
}
