/// An open purchase-order line, from /purchase/orders/outstanding-lines/page.
class PoLine {
  PoLine.fromJson(Map<String, dynamic> json)
    : docNo = json['docNo'] as String,
      subDocNo = (json['subDocNo'] as String?) ?? '00',
      lineNo = (json['lineNo'] as num).toInt(),
      docDate = DateTime.tryParse((json['docDate'] as String?) ?? ''),
      prodTypeCode = (json['prodTypeCode'] as String?) ?? 'BOOK',
      prodCode = json['prodCode'] as String,
      description = (json['prodDesc'] as String?) ?? json['prodCode'] as String,
      barcode = (json['barcode'] as String?) ?? '',
      outstandingQty = ((json['outstandingQty'] as num?) ?? 0).toDouble(),
      unitPrice = ((json['unitPrice'] as num?) ?? 0).toDouble(),
      discInd = json['discInd'] == '%' ? '%' : r'$',
      discVal = ((json['discVal'] as num?) ?? 0).toDouble(),
      currCode = ((json['currCode'] as String?) ?? '').trim(),
      lockedBy = json['lockedBy'] as String?;

  final String docNo;
  final String subDocNo;
  final int lineNo;
  final DateTime? docDate;
  final String prodTypeCode;
  final String prodCode;
  final String description;
  final String barcode;
  final double outstandingQty;
  final double unitPrice;
  final String discInd;
  final double discVal;

  /// Blank on older orders.
  final String currCode;

  /// Another unfinished receive already holds this PO.
  final String? lockedBy;

  String get key => '$docNo/$subDocNo/$lineNo';

  bool matches(String code) => code == barcode || code == prodCode;

  bool isIn(String currency) => currCode.isEmpty || currCode == currency;
}

/// Same rounding as the web app and the server's approval check.
double roundMoney(double value) {
  return ((value + value.sign * 2.220446049250313e-16) * 100).round() / 100;
}

double unitNettOf(double unitPrice, String discInd, double discVal) =>
    discInd == '%' ? unitPrice - unitPrice * discVal / 100 : unitPrice - discVal;

/// One item on the invoice being received. Prices are in the invoice currency.
class ReceiveLine {
  const ReceiveLine({
    required this.prodTypeCode,
    required this.prodCode,
    required this.description,
    required this.barcode,
    required this.qty,
    required this.unitPrice,
    required this.discInd,
    required this.discVal,
    this.order,
  });

  ReceiveLine.fromOrder(PoLine line, this.qty)
    : order = line,
      prodTypeCode = line.prodTypeCode,
      prodCode = line.prodCode,
      description = line.description,
      barcode = line.barcode,
      unitPrice = line.unitPrice,
      discInd = line.discInd,
      discVal = line.discVal;

  /// The order line this fills. Null when the item was not on an open order;
  /// the server then raises an order for it.
  final PoLine? order;
  final String prodTypeCode;
  final String prodCode;
  final String description;
  final String barcode;
  final double qty;
  final double unitPrice;
  final String discInd;
  final double discVal;

  String get key => order?.key ?? 'no-order/$prodTypeCode/$prodCode';

  double get unitNett => unitNettOf(unitPrice, discInd, discVal);
  double get amount => roundMoney(qty * unitNett);

  /// More than the order line still has due.
  bool get isOver => order != null && qty > order!.outstandingQty;
  bool get canTakeMore => order == null || qty < order!.outstandingQty;

  bool matches(String code) => code == barcode || code == prodCode;

  ReceiveLine copyWith({double? qty, double? unitPrice, String? discInd, double? discVal}) => ReceiveLine(
    order: order,
    prodTypeCode: prodTypeCode,
    prodCode: prodCode,
    description: description,
    barcode: barcode,
    qty: qty ?? this.qty,
    unitPrice: unitPrice ?? this.unitPrice,
    discInd: discInd ?? this.discInd,
    discVal: discVal ?? this.discVal,
  );
}

class InvoiceCharge {
  const InvoiceCharge({required this.code, required this.description, required this.amount});

  final String code;
  final String description;
  final double amount;
}

/// What the supplier's invoice says, in the invoice currency.
class SupplierInvoice {
  const SupplierInvoice({
    required this.number,
    required this.date,
    required this.warehouse,
    required this.currCode,
    required this.exchRate,
    required this.gstRate,
    required this.subTotal,
    required this.gst,
    required this.charges,
  });

  final String number;
  final DateTime date;
  final String warehouse;
  final String currCode;

  /// Local currency per unit of [currCode]. Used for stock cost, never for matching.
  final double exchRate;
  final double gstRate;

  /// Goods only: before GST and charges.
  final double subTotal;
  final double gst;
  final List<InvoiceCharge> charges;

  double get chargesTotal => totalOf(charges);
  double get total => roundMoney(subTotal + gst + chargesTotal);

  static double totalOf(List<InvoiceCharge> charges) =>
      roundMoney(charges.fold(0, (sum, charge) => sum + charge.amount));

  /// How far the GST on an invoice may be from the calculated one: suppliers
  /// round each line, so a few cents either way is normal.
  static const gstTolerance = 0.05;

  static double autoGst(double subTotal, double gstRate) => roundMoney(subTotal * gstRate / 100);

  static bool isGstAllowed(double gst, double subTotal, double gstRate) =>
      gst >= 0 && roundMoney((gst - autoGst(subTotal, gstRate)).abs()) <= gstTolerance;
}

double itemsTotal(Iterable<ReceiveLine> lines) => roundMoney(lines.fold(0, (sum, line) => sum + line.amount));

/// Items minus invoice subtotal: zero when they agree, negative while items are missing.
double matchDifference(SupplierInvoice invoice, Iterable<ReceiveLine> lines) =>
    roundMoney(itemsTotal(lines) - invoice.subTotal);

/// Body for POST /purchase/receives, following the web app's purchase-receive screen.
Map<String, dynamic> buildReceivePayload({
  required String companyId,
  required String branchId,
  required String suppCode,
  required String? gstCode,
  required String? shipMode,
  required String? creditTerm,
  required DateTime today,
  required SupplierInvoice invoice,
  required List<ReceiveLine> lines,
}) {
  String day(DateTime date) => date.toIso8601String().substring(0, 10);
  double local(double amount) => roundMoney(amount * invoice.exchRate);
  final received = [
    for (final line in lines)
      if (line.qty > 0) line,
  ];
  return {
    'companyId': companyId,
    'branchId': branchId,
    'appInd': 'PR',
    'docStatus': 'OPEN',
    'docDate': day(today),
    'suppCode': suppCode,
    'suppDocNo': invoice.number,
    'suppDocDate': day(invoice.date),
    'warehouseCode': invoice.warehouse,
    'shipMode': shipMode,
    'crTerm': creditTerm,
    'currCode': invoice.currCode,
    'exchRate': invoice.exchRate,
    'gstCode': gstCode,
    'gstPercentage': invoice.gstRate,
    'gstAmount': invoice.gst,
    'docAmountFC': invoice.subTotal,
    'docAmountLC': local(invoice.subTotal),
    'totalChargesAmt': invoice.chargesTotal,
    'totalChargesAmtLC': local(invoice.chargesTotal),
    'charges': [
      for (final charge in invoice.charges)
        {'chargesCode': charge.code, 'amountFC': charge.amount, 'amountLC': local(charge.amount)},
    ],
    'details': [
      for (final (index, line) in received.indexed)
        {
          'lineNo': index + 1,
          'prodTypeCode': line.prodTypeCode,
          'prodCode': line.prodCode,
          'prodDesc': line.description,
          'qty': line.qty,
          'qtyGood': line.qty,
          'qtyBad': 0,
          'unitPrice': line.unitPrice,
          'discInd': line.discInd,
          'discVal': line.discVal,
          'nettPrice': line.unitNett,
          if (line.order case final order?) ...{
            'poNo': order.docNo,
            'poSubDocNo': order.subDocNo,
            'poLineNO': order.lineNo,
          },
        },
    ],
  };
}
