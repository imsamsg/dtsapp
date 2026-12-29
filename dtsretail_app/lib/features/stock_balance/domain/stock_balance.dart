/// Quick filters over the search results. [apiValue] is the server's name.
enum StockFilter {
  all('All', 'ALL'),
  inStock('In stock', 'IN_STOCK'),
  low('Low', 'LOW'),
  zero('Zero', 'ZERO'),
  belowZero('Below 0', 'NEGATIVE');

  const StockFilter(this.label, this.apiValue);
  final String label;
  final String apiValue;
}

enum StockSort {
  code('Code A-Z', 'CODE'),
  title('Title A-Z', 'TITLE'),
  mostStock('Stock high-low', 'ON_HAND', descending: true),
  leastStock('Stock low-high', 'ON_HAND');

  const StockSort(this.label, this.apiValue, {this.descending = false});
  final String label;
  final String apiValue;
  final bool descending;
}

typedef StockQuery = ({
  String companyId,
  String text,
  StockFilter filter,
  StockSort sort,
  String? productTypeCode,
  String? categoryCode,

  /// Counts one warehouse only. All of them when null.
  String? warehouse,
});

/// What one warehouse holds of a product.
class WarehouseQty {
  const WarehouseQty({required this.code, required this.onHand, this.minimum = 0, this.isLow = false});

  final String code;
  final int onHand;

  /// Zero when the warehouse has none set for the product.
  final int minimum;

  /// Below [minimum].
  final bool isLow;
}

/// One product in the search results.
class ProductBalance {
  const ProductBalance({
    required this.companyId,
    required this.productTypeCode,
    required this.productCode,
    required this.title,
    required this.barcode,
    required this.imageUrl,
    required this.onHand,
    required this.available,
    required this.warehouses,
  });

  final String companyId;
  final String productTypeCode;
  final String productCode;
  final String title;
  final String barcode;
  final String? imageUrl;
  final int onHand;
  final int available;
  final List<WarehouseQty> warehouses;

  bool get isLow => warehouses.any((w) => w.isLow);

  /// Low ones first, then those holding stock, then the empty ones.
  List<WarehouseQty> get warehousesByInterest {
    int rank(WarehouseQty w) => w.isLow || w.onHand < 0 ? 0 : (w.onHand == 0 ? 2 : 1);
    return [for (var i = 0; i < 3; i++) ...warehouses.where((w) => rank(w) == i)];
  }
}

class ProductBalancePage {
  const ProductBalancePage({required this.items, required this.total, required this.isLast});

  final List<ProductBalance> items;
  final int total;
  final bool isLast;
}

/// Stock figures of one warehouse, or of all of them together.
class StockFigures {
  const StockFigures({
    required this.onHand,
    required this.available,
    required this.incoming,
    this.minimum = 0,
    this.isLow = false,
  });

  static const none = StockFigures(onHand: 0, available: 0, incoming: 0);

  final int onHand;
  final int available;

  /// On open purchase orders and on the way from other warehouses.
  final int incoming;
  final int minimum;
  final bool isLow;
}

/// One product with its stock in every warehouse.
class StockItem {
  const StockItem({
    required this.title,
    required this.barcode,
    required this.publisher,
    required this.imageUrl,
    required this.total,
    required this.warehouses,
  });

  final String title;
  final String barcode;
  final String publisher;
  final String? imageUrl;
  final StockFigures total;

  /// By warehouse code, in the server's order.
  final Map<String, StockFigures> warehouses;

  /// A warehouse the server does not list has never stocked the product.
  StockFigures figures(String? warehouse) => warehouse == null ? total : warehouses[warehouse] ?? StockFigures.none;
}
