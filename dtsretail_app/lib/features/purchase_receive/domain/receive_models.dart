/// An open purchase-order line, from /purchase/orders/outstanding-lines.
class PoLine {
  PoLine.fromJson(Map<String, dynamic> json)
    : docNo = json['docNo'] as String,
      subDocNo = (json['subDocNo'] as String?) ?? '00',
      lineNo = (json['lineNo'] as num).toInt(),
      prodTypeCode = (json['prodTypeCode'] as String?) ?? 'BOOK',
      prodCode = json['prodCode'] as String,
      description = (json['prodDesc'] as String?) ?? json['prodCode'] as String,
      barcode = (json['barcode'] as String?) ?? '',
      outstandingQty = ((json['outstandingQty'] as num?) ?? 0).toDouble(),
      unitPrice = ((json['unitPrice'] as num?) ?? 0).toDouble(),
      discInd = json['discInd'] == '%' ? '%' : r'$',
      discVal = ((json['discVal'] as num?) ?? 0).toDouble(),
      warehouse = json['warehouse'] as String?,
      lockedBy = json['lockedBy'] as String?,
      headerGst = ((json['headerGstAmt'] as num?) ?? 0).toDouble(),
      headerSubTotal = ((json['headerSubTotal'] as num?) ?? 0).toDouble();

  final String docNo;
  final String subDocNo;
  final int lineNo;
  final String prodTypeCode;
  final String prodCode;
  final String description;
  final String barcode;
  final double outstandingQty;
  final double unitPrice;
  final String discInd;
  final double discVal;
  final String? warehouse;

  /// Another unfinished receive already holds this PO.
  final String? lockedBy;
  final double headerGst;
  final double headerSubTotal;

  String get key => '$docNo/$subDocNo/$lineNo';

  double get unitNett => discInd == '%' ? unitPrice - unitPrice * discVal / 100 : unitPrice - discVal;

  /// Tax rate the PO was raised with.
  double get gstRate => headerSubTotal > 0 ? (headerGst / headerSubTotal * 10000).round() / 100 : 0;

  bool matches(String code) => code == barcode || code == prodCode;
}

/// Same rounding as the web app and the server's approval check.
double roundMoney(double value, [int decimals = 2]) {
  final factor = decimals == 2 ? 100.0 : 10000.0;
  return ((value + value.sign * 2.220446049250313e-16) * factor).round() / factor;
}

/// Money on one receive, in the order's currency.
class ReceiveTotals {
  ReceiveTotals(List<PoLine> lines, Map<String, double> received, this.gstRate)
    : items = [for (final line in lines) if ((received[line.key] ?? 0) > 0) line],
      amount = roundMoney(
        lines.fold(0, (sum, line) => sum + roundMoney((received[line.key] ?? 0) * line.unitNett)),
      );

  final List<PoLine> items;
  final double amount;
  final double gstRate;

  double get gst => roundMoney(amount * gstRate / 100, 4);
}

/// Body for POST /purchase/receives, following the web app's purchase-receive screen.
Map<String, dynamic> buildReceivePayload({
  required String companyId,
  required String branchId,
  required String suppCode,
  required String warehouseCode,
  required String currCode,
  required double exchRate,
  required String? gstCode,
  required String supplierDocNo,
  required DateTime date,
  required ReceiveTotals totals,
  required Map<String, double> received,
}) {
  return {
    'companyId': companyId,
    'branchId': branchId,
    'appInd': 'PR',
    'docStatus': 'OPEN',
    'docDate': date.toIso8601String().substring(0, 10),
    'suppCode': suppCode,
    'suppDocNo': supplierDocNo.isEmpty ? null : supplierDocNo,
    'warehouseCode': warehouseCode,
    'currCode': currCode,
    'exchRate': exchRate,
    'gstCode': gstCode,
    'gstPercentage': totals.gstRate,
    'gstAmount': totals.gst,
    'docAmountFC': totals.amount,
    'docAmountLC': roundMoney(totals.amount * exchRate),
    'details': [
      for (final (index, line) in totals.items.indexed)
        {
          'lineNo': index + 1,
          'prodTypeCode': line.prodTypeCode,
          'prodCode': line.prodCode,
          'prodDesc': line.description,
          'qty': received[line.key],
          'qtyGood': received[line.key],
          'qtyBad': 0,
          'unitPrice': line.unitPrice,
          'discInd': line.discInd,
          'discVal': line.discVal,
          'nettPrice': line.unitNett,
          'poNo': line.docNo,
          'poSubDocNo': line.subDocNo,
          'poLineNO': line.lineNo,
        },
    ],
  };
}
