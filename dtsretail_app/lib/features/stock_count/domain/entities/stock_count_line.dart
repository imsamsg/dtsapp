class StockCountLine {
  const StockCountLine({
    required this.productCode,
    required this.productTypeCode,
    required this.productTitle,
    required this.priceWithGst,
    required this.cost,
    required this.countQty,
    this.compQty,
    this.barcode = '',
  });

  final String productCode;
  final String productTypeCode;
  final String productTitle;
  final double priceWithGst;
  final double cost;
  final double countQty;
  final String barcode;

  /// System (on-hand good) quantity in the counted warehouse; null until read.
  final double? compQty;

  /// Negative is short, positive is excess. The server only adjusts stock for
  /// lines that carry this, so it must be sent with every line.
  double? get variance => compQty == null ? null : countQty - compQty!;

  bool isProduct(String typeCode, String code) => productTypeCode == typeCode && productCode == code;

  StockCountLine copyWith({double? countQty, double? compQty}) => StockCountLine(
    productCode: productCode,
    productTypeCode: productTypeCode,
    productTitle: productTitle,
    priceWithGst: priceWithGst,
    cost: cost,
    countQty: countQty ?? this.countQty,
    compQty: compQty ?? this.compQty,
    barcode: barcode,
  );
}
