import 'receive_models.dart';

/// A product the server found whose barcode, code or alternate code is
/// exactly the code on a scanned line.
class ScanProduct {
  const ScanProduct({
    required this.productTypeCode,
    required this.productCode,
    required this.title,
    required this.barcode,
    this.imageUrl,
    this.price,
    this.isNettPrice = false,
  });

  ScanProduct.fromJson(Map<String, dynamic> json)
    : productTypeCode = (json['productTypeCode'] as String?) ?? 'BOOK',
      productCode = json['productCode'] as String,
      title = (json['productTitle'] as String?) ?? json['productCode'] as String,
      barcode = (json['productBarcode'] as String?) ?? '',
      imageUrl = json['prodImage'] as String?,
      price = (json['productPriceWgst'] as num?)?.toDouble(),
      isNettPrice = json['productPriceNettYN'] == true;

  final String productTypeCode;
  final String productCode;
  final String title;
  final String barcode;
  final String? imageUrl;

  /// Selling price with GST.
  final double? price;
  final bool isNettPrice;

  String get key => '$productTypeCode/$productCode';
}

typedef SupplierChoice = ({String suppCode, String name, double score});

/// One item line as read from the invoice. Numbers that were not clearly read
/// are null.
class ScannedItem {
  ScannedItem({
    required this.description,
    required this.code,
    required this.quantity,
    required this.unitPrice,
    required this.amount,
    required this.confidence,
    required this.products,
  });

  ScannedItem.fromJson(Map<String, dynamic> json)
    : description = ((json['description'] as String?) ?? '').trim(),
      code = ((json['code'] as String?) ?? '').trim(),
      quantity = (json['quantity'] as num?)?.toDouble(),
      unitPrice = (json['unitPrice'] as num?)?.toDouble(),
      amount = (json['amount'] as num?)?.toDouble(),
      confidence = ((json['confidence'] as num?) ?? 0).toDouble(),
      products = [
        for (final p in (json['products'] as List?) ?? const []) ScanProduct.fromJson(p as Map<String, dynamic>),
      ];

  final String description;
  final String code;
  final double? quantity;

  /// Price of one before discount, as printed.
  final double? unitPrice;

  /// The line total as printed: what the user pays for the line, after discount.
  final double? amount;
  final double confidence;

  /// Exactly one: the product. None: not in the catalogue. Several: the user chooses.
  final List<ScanProduct> products;

  bool get isExactMatch => products.length == 1;

  String get label => description.isNotEmpty ? description : code;

  /// The invoice price of the line: unit price, discount % and nett price
  /// each. Unit price falls back to the nett price when only the line total
  /// is printed, and the discount is what makes the line total.
  InvoicePrice get price => InvoicePrice.read(quantity: quantity, unitPrice: unitPrice, amount: amount);
}

/// Unit price before discount, discount in %, and the nett price of one.
class InvoicePrice {
  const InvoicePrice({required this.unitPrice, required this.discountPercent});

  factory InvoicePrice.read({double? quantity, double? unitPrice, double? amount}) {
    final qty = quantity ?? 0;
    final nett = qty > 0 && amount != null && amount > 0 ? amount / qty : null;
    final unit = unitPrice ?? nett;
    if (unit == null) return const InvoicePrice(unitPrice: null, discountPercent: 0);
    if (nett == null || unit <= 0 || nett >= unit) return InvoicePrice(unitPrice: unit, discountPercent: 0);
    return InvoicePrice(unitPrice: unit, discountPercent: _round(100 * (1 - nett / unit), 4));
  }

  /// Null when the invoice shows no price for the line.
  final double? unitPrice;
  final double discountPercent;

  double? get nett => unitPrice == null ? null : unitNettOf(unitPrice!, '%', discountPercent);

  static double _round(double value, int places) {
    final factor = places == 4 ? 10000 : 100;
    return (value * factor).round() / factor;
  }
}

/// What a supplier invoice photo says, with the supplier and products the
/// server matched.
class ScannedInvoice {
  ScannedInvoice({
    required this.vendorName,
    required this.supplier,
    required this.supplierChoices,
    required this.invoiceNo,
    required this.invoiceDate,
    required this.subtotal,
    required this.tax,
    required this.total,
    required this.lines,
  });

  ScannedInvoice.fromJson(Map<String, dynamic> json)
    : vendorName = ((json['vendorName'] as String?) ?? '').trim(),
      supplier = _choice(json['supplier']),
      supplierChoices = [
        for (final c in (json['supplierChoices'] as List?) ?? const []) ?_choice(c),
      ],
      invoiceNo = ((json['invoiceNo'] as String?) ?? '').trim(),
      invoiceDate = parseInvoiceDate(json['invoiceDate'] as String?),
      subtotal = (json['subtotal'] as num?)?.toDouble(),
      tax = (json['tax'] as num?)?.toDouble(),
      total = (json['total'] as num?)?.toDouble(),
      lines = [for (final l in (json['lines'] as List?) ?? const []) ScannedItem.fromJson(l as Map<String, dynamic>)];

  /// The supplier name printed on the invoice, blank when none was read.
  final String vendorName;

  /// Set only when one supplier clearly has the printed name.
  final SupplierChoice? supplier;
  final List<SupplierChoice> supplierChoices;
  final String invoiceNo;
  final DateTime? invoiceDate;
  final double? subtotal;
  final double? tax;
  final double? total;
  final List<ScannedItem> lines;

  static SupplierChoice? _choice(Object? json) {
    if (json is! Map<String, dynamic> || json['suppCode'] is! String) return null;
    return (
      suppCode: json['suppCode'] as String,
      name: (json['suppName'] as String?) ?? json['suppCode'] as String,
      score: ((json['score'] as num?) ?? 0).toDouble(),
    );
  }
}

const _months = {
  'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'may': 5, 'jun': 6,
  'jul': 7, 'aug': 8, 'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12,
};

/// Reads the date as invoices here print it: day first ("28/12/2026",
/// "28-12-26", "28 Dec 2026"), or ISO. Null when it is not clearly a date.
DateTime? parseInvoiceDate(String? text) {
  if (text == null) return null;
  final s = text.trim().toLowerCase();
  DateTime? make(int y, int m, int d) {
    if (y < 100) y += 2000;
    if (m < 1 || m > 12 || d < 1 || d > 31) return null;
    final date = DateTime(y, m, d);
    return date.month == m ? date : null;
  }

  if (RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})').firstMatch(s) case final m?) {
    return make(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
  }
  if (RegExp(r'^(\d{1,2})[/.\-](\d{1,2})[/.\-](\d{2}|\d{4})$').firstMatch(s) case final m?) {
    return make(int.parse(m[3]!), int.parse(m[2]!), int.parse(m[1]!));
  }
  if (RegExp(r'^(\d{1,2})[\s\-]+([a-z]{3})[a-z]*[\s\-,]+(\d{2}|\d{4})$').firstMatch(s) case final m?) {
    final month = _months[m[2]];
    return month == null ? null : make(int.parse(m[3]!), month, int.parse(m[1]!));
  }
  if (RegExp(r'^([a-z]{3})[a-z]*\s+(\d{1,2}),?\s+(\d{4})$').firstMatch(s) case final m?) {
    final month = _months[m[1]];
    return month == null ? null : make(int.parse(m[3]!), month, int.parse(m[2]!));
  }
  return null;
}
