import '../../../shared/warehouse/warehouse.dart';
import '../../product/domain/entities/product.dart';
import '../../stock_count/domain/entities/stock_count_line.dart';
import '../../stock_pick/domain/entities/stock_pick_line.dart';

/// What Quick Add can put a product into.
enum QuickAddType {
  adj('Stock Adj'),
  count('Count'),
  pick('Pick');

  const QuickAddType(this.label);
  final String label;

  static QuickAddType? byName(String? name) => values.asNameMap()[name];
}

/// A pick or count that Quick Add has used.
class QuickAddDoc {
  const QuickAddDoc({
    required this.type,
    required this.docNo,
    required this.warehouse,
    this.shelf,
    this.itemCount = 0,
  });

  final QuickAddType type;
  final String docNo;
  final String warehouse;

  /// Counts only.
  final String? shelf;
  final int itemCount;

  bool isSame(QuickAddType otherType, String otherDocNo) => type == otherType && docNo == otherDocNo;

  Map<String, dynamic> toJson() => {
    'type': type.name,
    'docNo': docNo,
    'warehouse': warehouse,
    'shelf': ?shelf,
    'items': itemCount,
  };

  /// Null for anything that is not a saved document.
  static QuickAddDoc? fromJson(Object? json) {
    if (json is! Map) return null;
    final type = QuickAddType.byName(json['type'] as String?);
    final docNo = json['docNo'];
    if (type == null || docNo is! String || docNo.isEmpty) return null;
    return QuickAddDoc(
      type: type,
      docNo: docNo,
      warehouse: json['warehouse'] as String? ?? '',
      shelf: json['shelf'] as String?,
      itemCount: (json['items'] as num?)?.toInt() ?? 0,
    );
  }
}

/// The warehouses Quick Add and the stock panel offer.
List<Warehouse> activeWarehouses(List<Warehouse> all) => [
  for (final warehouse in all)
    if (warehouse.isActive) warehouse,
];

/// The first of [preferred] that is offered, else one of the branch, else the
/// first.
String? defaultWarehouse(List<Warehouse> offered, List<String?> preferred, String branchId) {
  for (final code in preferred) {
    if (code != null && offered.any((w) => w.code == code)) return code;
  }
  for (final w in offered) {
    if (w.branchCode == branchId) return w.code;
  }
  return offered.isEmpty ? null : offered.first.code;
}

/// A typed shelf number as it is kept.
String shelfNumber(String text) => text.trim().toUpperCase();

/// Newest document number first.
List<T> newestFirst<T>(Iterable<T> docs, String Function(T) docNo) =>
    [...docs]..sort((a, b) => docNo(b).compareTo(docNo(a)));

double pickQtyOf(List<StockPickLine> lines, Product product) => lines
    .where((line) => line.isProduct(product.productTypeCode, product.productCode))
    .fold(0, (sum, line) => sum + line.qty);

/// [lines] with [qty] more of [product]: on its line when it has one, else on a
/// new line at the end.
List<StockPickLine> addToPickLines(List<StockPickLine> lines, Product product, double qty) {
  final at = lines.indexWhere((line) => line.isProduct(product.productTypeCode, product.productCode));
  if (at != -1) {
    return [...lines]..[at] = lines[at].withQty(lines[at].qty + qty);
  }
  return [
    ...lines,
    StockPickLine(
      productCode: product.productCode,
      productTypeCode: product.productTypeCode,
      productTitle: product.productTitle,
      priceWithGst: product.priceWithGst,
      priceWithoutGst: product.priceWithoutGst,
      cost: product.cost,
      qty: qty,
      barcode: product.productBarcode,
      imageUrl: product.imageUrl,
    ),
  ];
}

/// Where [product] stands on [shelf] of a count before adding.
typedef ShelfStand = ({
  /// Already on that shelf.
  double onShelf,

  /// Counted with no shelf. It moves to the shelf of the next add, as a line
  /// with shelves is counted as their sum.
  double unshelved,
});

ShelfStand shelfStand(List<StockCountLine> lines, Product product, String shelf) {
  for (final line in lines) {
    if (!line.isProduct(product.productTypeCode, product.productCode)) continue;
    return (
      onShelf: line.shelves.where((s) => s.isShelf(shelf)).fold<double>(0, (sum, s) => sum + s.quantity),
      unshelved: line.shelves.isEmpty ? line.countQty : 0,
    );
  }
  return (onShelf: 0, unshelved: 0);
}

/// [lines] with [qty] more of [product] on [shelf]. The same shelf adds up,
/// another shelf gets its own entry on the product's line.
List<StockCountLine> addToCountLines(List<StockCountLine> lines, Product product, String shelf, double qty) {
  final at = lines.indexWhere((line) => line.isProduct(product.productTypeCode, product.productCode));
  if (at == -1) {
    return [
      ...lines,
      StockCountLine(
        productCode: product.productCode,
        productTypeCode: product.productTypeCode,
        productTitle: product.productTitle,
        priceWithGst: product.priceWithGst,
        cost: product.cost,
        countQty: qty,
        barcode: product.productBarcode,
        shelves: [CountShelf(shelfId: shelf, quantity: qty)],
      ),
    ];
  }
  final line = lines[at];
  final shelves = [...line.shelves];
  final same = shelves.indexWhere((s) => s.isShelf(shelf));
  if (same != -1) {
    shelves[same] = CountShelf(shelfId: shelves[same].shelfId, quantity: shelves[same].quantity + qty);
  } else {
    final carried = line.shelves.isEmpty ? line.countQty : 0.0;
    shelves.add(CountShelf(shelfId: shelf, quantity: carried + qty));
  }
  return [...lines]..[at] = line.copyWith(shelves: shelves);
}

/// The shelves already used in a count, in order.
List<String> shelvesOf(List<StockCountLine> lines) =>
    ({for (final line in lines) for (final shelf in line.shelves) shelfNumber(shelf.shelfId)}.toList()..sort());
