import 'product.dart';

/// A product's stock in one warehouse.
class WarehouseStock {
  const WarehouseStock({required this.code, required this.description, required this.onHand, this.isLow = false});

  final String code;
  final String description;
  final int onHand;

  /// Below the warehouse's own minimum quantity.
  final bool isLow;

  bool get isAlert => onHand < 0 || isLow;

  StockLevel get level {
    if (onHand <= 0) return StockLevel.outOfStock;
    return isLow ? StockLevel.lowStock : StockLevel.inStock;
  }
}

class StockOverview {
  const StockOverview({required this.totalOnHand, required this.warehouses});

  final int totalOnHand;
  final List<WarehouseStock> warehouses;

  /// A warehouse the server does not list has never stocked the product.
  WarehouseStock warehouse(String code) => warehouses.firstWhere(
    (w) => w.code == code,
    orElse: () => WarehouseStock(code: code, description: code, onHand: 0),
  );
}

/// What one supplier charges, in the supplier's currency.
class SupplierPrice {
  const SupplierPrice({
    required this.code,
    required this.name,
    required this.isDefault,
    required this.currency,
    required this.price,
    required this.nett,
    required this.discount,
    this.leadTimeDays,
    this.rate,
    this.isLocal = false,
  });

  final String code;
  final String name;
  final bool isDefault;
  final String currency;
  final double price;
  final double nett;

  /// Ready to show, for example `10%`. Empty when there is none.
  final String discount;
  final int? leadTimeDays;

  /// Local currency per unit of [currency]. Null when no rate could be loaded.
  final double? rate;
  final bool isLocal;
}

/// One line of the product's stock ledger.
class StockMovement {
  const StockMovement({
    required this.type,
    required this.date,
    required this.documentNo,
    required this.warehouseCode,
    required this.quantity,
    required this.isOut,
    required this.nett,
    required this.cost,
  });

  final String type;
  final DateTime? date;
  final String documentNo;
  final String warehouseCode;
  final int quantity;
  final bool isOut;
  final double nett;
  final double cost;
}
