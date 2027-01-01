String _text(Object? value) => value?.toString().trim() ?? '';
double _number(Object? value) => (value as num?)?.toDouble() ?? 0;

enum AdjustMode {
  increase('INCREASE', 'Increase'),
  decrease('DECREASE', 'Decrease');

  const AdjustMode(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static AdjustMode from(Object? value) => _text(value).toUpperCase() == 'INCREASE' ? increase : decrease;
}

class AdjustmentReason {
  const AdjustmentReason({required this.code, required this.label, this.defaultMode});

  final String code;
  final String label;
  final AdjustMode? defaultMode;
}

class AdjustmentContext {
  const AdjustmentContext({required this.reasons, required this.onHand});

  factory AdjustmentContext.fromJson(Map<String, dynamic> json) => AdjustmentContext(
    reasons: [
      for (final reason in (json['reasons'] as List? ?? const []).cast<Map<String, dynamic>>())
        AdjustmentReason(
          code: _text(reason['code']),
          label: _text(reason['label']).isEmpty ? _text(reason['code']) : _text(reason['label']),
          defaultMode: _text(reason['defaultMode']).isEmpty ? null : AdjustMode.from(reason['defaultMode']),
        ),
    ],
    onHand: _number((json['product'] as Map<String, dynamic>?)?['onHand']),
  );

  final List<AdjustmentReason> reasons;
  final double onHand;
}

class AdjustmentLine {
  const AdjustmentLine({
    required this.productCode,
    required this.productTypeCode,
    required this.mode,
    required this.quantity,
  });

  final String productCode;
  final String productTypeCode;
  final AdjustMode mode;
  final double quantity;

  Map<String, dynamic> toJson() => {
    'productCode': productCode,
    'productTypeCode': productTypeCode,
    'mode': mode.apiValue,
    'quantity': quantity,
  };
}

/// A saved adjustment that is not approved yet.
class AdjustmentDraft {
  const AdjustmentDraft({
    required this.docNo,
    required this.warehouse,
    required this.reason,
    required this.lines,
    this.docDate,
    this.reference,
    this.remarks,
    this.savedAt,
  });

  factory AdjustmentDraft.fromJson(Map<String, dynamic> json) {
    final header = json['header'] as Map<String, dynamic>;
    String? optional(String key) => _text(header[key]).isEmpty ? null : _text(header[key]);
    return AdjustmentDraft(
      docNo: _text(header['docNo']),
      warehouse: _text(header['whseCode']),
      reason: _text(header['adjustType']),
      docDate: optional('docDate'),
      reference: optional('adjustRef') ?? optional('reference'),
      remarks: optional('remarks'),
      savedAt: DateTime.tryParse(_text(header['dateUpdated'] ?? header['dateCreated'])),
      lines: [
        for (final line in (json['lines'] as List? ?? const []).cast<Map<String, dynamic>>())
          AdjustmentLine(
            productCode: _text(line['prodCode']),
            productTypeCode: _text(line['prodTypeCode']),
            mode: AdjustMode.from(line['adjMode']),
            quantity: _number(line['qty']).abs(),
          ),
      ],
    );
  }

  final String docNo;
  final String warehouse;
  final String reason;
  final List<AdjustmentLine> lines;
  final String? docDate;
  final String? reference;
  final String? remarks;
  final DateTime? savedAt;
}

class AdjustmentRequest {
  const AdjustmentRequest({
    required this.companyId,
    required this.branchId,
    required this.warehouseCode,
    required this.reason,
    required this.draft,
    required this.lines,
    this.docDate,
    this.reference,
    this.remarks,
  });

  final String companyId;
  final String branchId;
  final String warehouseCode;
  final String reason;

  /// False saves it approved. Stock is never applied from the app.
  final bool draft;
  final List<AdjustmentLine> lines;
  final String? docDate;
  final String? reference;
  final String? remarks;

  Map<String, dynamic> toJson() => {
    'companyId': companyId,
    'branchId': branchId,
    'warehouseCode': warehouseCode,
    'docDate': ?docDate,
    'reason': reason,
    'reference': ?reference,
    'remarks': ?remarks,
    'applyStock': false,
    'draft': draft,
    'lines': [for (final line in lines) line.toJson()],
  };
}

class AdjustmentResult {
  const AdjustmentResult({required this.docNo, required this.status});

  factory AdjustmentResult.fromJson(Map<String, dynamic> json) =>
      AdjustmentResult(docNo: _text(json['docNo']), status: _text(json['status']));

  final String docNo;
  final String status;
}
