import 'shift_bill.dart';

class HourlySales {
  const HourlySales({required this.hour, required this.amount, required this.bills});

  /// Start of the hour.
  final DateTime hour;
  final double amount;
  final int bills;
}

class ProductSales {
  const ProductSales({required this.productCode, required this.title, required this.quantity, required this.amount});

  final String productCode;
  final String title;
  final int quantity;
  final double amount;
}

/// Figures worked out from the shift's receipts.
class ShiftSalesInsights {
  const ShiftSalesInsights({required this.hourly, required this.topProducts, required this.discounts});

  factory ShiftSalesInsights.fromBills(List<ShiftBill> bills, {int productLimit = 5}) {
    return ShiftSalesInsights(
      hourly: _hourly(bills),
      topProducts: _topProducts(bills).take(productLimit).toList(),
      discounts: bills.fold(0.0, (sum, b) => sum + b.discount),
    );
  }

  /// Every hour from the first sale to the last, quiet hours included. Empty
  /// when the sales span more than a day, where single hours stop being useful.
  final List<HourlySales> hourly;
  final List<ProductSales> topProducts;
  final double discounts;

  HourlySales? get busiestHour =>
      hourly.isEmpty ? null : hourly.reduce((best, h) => h.amount > best.amount ? h : best);

  static List<HourlySales> _hourly(List<ShiftBill> bills) {
    final byHour = <DateTime, HourlySales>{};
    for (final bill in bills) {
      final at = bill.soldAt;
      if (at == null) continue;
      final hour = DateTime(at.year, at.month, at.day, at.hour);
      final current = byHour[hour];
      byHour[hour] = HourlySales(
        hour: hour,
        amount: (current?.amount ?? 0) + bill.total,
        bills: (current?.bills ?? 0) + 1,
      );
    }
    if (byHour.isEmpty) return const [];
    final hours = byHour.keys.toList()..sort();
    final span = hours.last.difference(hours.first).inHours;
    if (span >= 24) return const [];
    return [
      for (var i = 0; i <= span; i++)
        byHour[hours.first.add(Duration(hours: i))] ??
            HourlySales(hour: hours.first.add(Duration(hours: i)), amount: 0, bills: 0),
    ];
  }

  static List<ProductSales> _topProducts(List<ShiftBill> bills) {
    final byCode = <String, ProductSales>{};
    for (final line in bills.expand((b) => b.lines)) {
      if (line.productCode.isEmpty || line.isRefunded) continue;
      final current = byCode[line.productCode];
      byCode[line.productCode] = ProductSales(
        productCode: line.productCode,
        title: line.title,
        quantity: (current?.quantity ?? 0) + line.quantity,
        amount: (current?.amount ?? 0) + line.amount,
      );
    }
    return byCode.values.toList()
      ..sort((a, b) {
        final byQuantity = b.quantity.compareTo(a.quantity);
        return byQuantity != 0 ? byQuantity : b.amount.compareTo(a.amount);
      });
  }
}
