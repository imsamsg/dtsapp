import 'stock_pick_line.dart';

class StockPick {
  const StockPick({
    required this.companyId,
    required this.branchId,
    required this.stockPickId,
    required this.status,
    required this.whseCode,
    required this.stockPickDate,
    required this.totalItems,
    required this.totalQty,
    required this.totalNettPrice,
    required this.totalNettCost,
    required this.dateUpdated,
    required this.lines,
  });

  final String companyId;
  final String branchId;
  final String stockPickId;
  final String status;
  final String whseCode;
  final String stockPickDate;
  final int totalItems;
  final double totalQty;
  final double totalNettPrice;
  final double totalNettCost;
  final String dateUpdated;
  final List<StockPickLine> lines;

  bool get isOpen => status == 'OPEN';
}

class StockPickSearchResult {
  const StockPickSearchResult({required this.items, required this.totalElements, required this.totalPages});

  final List<StockPick> items;
  final int totalElements;
  final int totalPages;
}
