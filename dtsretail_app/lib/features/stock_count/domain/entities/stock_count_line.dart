/// How much of a counted product is on one shelf.
class CountShelf {
  const CountShelf({required this.shelfId, required this.quantity});

  final String shelfId;
  final double quantity;

  /// Shelf numbers match without regard to case or outer spaces.
  bool isShelf(String id) => shelfId.trim().toUpperCase() == id.trim().toUpperCase();
}

/// [shelves] changed to hold [qty] in total. More goes on the last shelf; less
/// comes off the last shelves first, and a shelf left empty is dropped.
List<CountShelf> fitShelves(List<CountShelf> shelves, double qty) {
  final fitted = [...shelves];
  var difference = qty - fitted.fold<double>(0, (sum, s) => sum + s.quantity);
  for (var i = fitted.length - 1; i >= 0 && difference != 0; i--) {
    final quantity = (fitted[i].quantity + difference).clamp(0, double.infinity).toDouble();
    difference -= quantity - fitted[i].quantity;
    fitted[i] = CountShelf(shelfId: fitted[i].shelfId, quantity: quantity);
  }
  return [for (final shelf in fitted) if (shelf.quantity > 0) shelf];
}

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
    this.shelves = const [],
  });

  final String productCode;
  final String productTypeCode;
  final String productTitle;
  final double priceWithGst;
  final double cost;
  final double countQty;
  final String barcode;

  /// Empty for a count kept without shelves. Otherwise they add up to
  /// [countQty].
  final List<CountShelf> shelves;

  /// System (on-hand good) quantity in the counted warehouse; null until read.
  final double? compQty;

  /// Negative is short, positive is excess. The server only adjusts stock for
  /// lines that carry this, so it must be sent with every line.
  double? get variance => compQty == null ? null : countQty - compQty!;

  bool isProduct(String typeCode, String code) => productTypeCode == typeCode && productCode == code;

  /// A new [countQty] moves the shelves with it, so they still add up.
  StockCountLine copyWith({double? countQty, double? compQty, List<CountShelf>? shelves}) {
    final newShelves =
        shelves ?? (countQty == null || this.shelves.isEmpty ? this.shelves : fitShelves(this.shelves, countQty));
    return StockCountLine(
      productCode: productCode,
      productTypeCode: productTypeCode,
      productTitle: productTitle,
      priceWithGst: priceWithGst,
      cost: cost,
      countQty: shelves != null && shelves.isNotEmpty
          ? shelves.fold<double>(0, (sum, s) => sum + s.quantity)
          : countQty ?? this.countQty,
      compQty: compQty ?? this.compQty,
      barcode: barcode,
      shelves: newShelves,
    );
  }

  /// Such as "A1 4 · A2 1".
  String get shelfSummary => shelves
      .map((s) => '${s.shelfId} ${s.quantity % 1 == 0 ? s.quantity.toStringAsFixed(0) : s.quantity}')
      .join(' · ');
}
