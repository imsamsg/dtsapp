import 'package:flutter/material.dart';
import '../../../app/theme/app_theme.dart';
import '../../../shared/widgets/app_components.dart';
import '../../pos_shift/presentation/shift_format.dart';
import '../domain/receive_models.dart';
import '../domain/scanned_invoice.dart';
import 'charge_sheet.dart';

/// What the user agreed a scanned line is: how many, and at what invoice price.
typedef CheckedItem = ({double qty, double unitPrice, double discountPercent});

/// Shows one scanned line against its product so the user can check the
/// quantity, invoice unit price, discount and nett price before adding it.
/// Pops a [CheckedItem].
class ScanItemSheet extends StatefulWidget {
  const ScanItemSheet({
    super.key,
    required this.item,
    required this.product,
    required this.currCode,
    this.initial,
    this.action = 'Add item',
  });

  final ScannedItem item;
  final ScanProduct product;
  final String currCode;

  /// What the user entered before, when checking the line again.
  final CheckedItem? initial;
  final String action;

  @override
  State<ScanItemSheet> createState() => _ScanItemSheetState();
}

class _ScanItemSheetState extends State<ScanItemSheet> {
  late final InvoicePrice _read = widget.item.price;
  late final _qty = TextEditingController(text: _text(widget.initial?.qty ?? widget.item.quantity, 0));
  late final _unit = TextEditingController(text: _text(widget.initial?.unitPrice ?? _read.unitPrice, 2));
  late final _disc = TextEditingController(text: _text(widget.initial?.discountPercent ?? _read.discountPercent, 2));
  late final _nett = TextEditingController(text: _text(_nettOf(), 2));

  /// Shortest text that keeps the value, with at least [places] decimals.
  static String _text(double? value, int places) {
    if (value == null) return '';
    var text = value.toStringAsFixed(4);
    while (text.contains('.') && text.endsWith('0') && text.split('.').last.length > places) {
      text = text.substring(0, text.length - 1);
    }
    return text.endsWith('.') ? text.substring(0, text.length - 1) : text;
  }

  double? get _qtyValue => double.tryParse(_qty.text.trim());
  double? get _unitValue => double.tryParse(_unit.text.trim());
  double get _discValue => double.tryParse(_disc.text.trim()) ?? 0;
  double? get _nettValue => double.tryParse(_nett.text.trim());

  double? _nettOf() {
    final unit = _unitValue ?? widget.initial?.unitPrice ?? _read.unitPrice;
    if (unit == null) return null;
    return unitNettOf(unit, '%', double.tryParse(_disc.text.trim()) ?? 0);
  }

  @override
  void dispose() {
    for (final c in [_qty, _unit, _disc, _nett]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Unit price or discount changed: the nett price follows.
  void _priceChanged() => setState(() => _nett.text = _text(_nettOf(), 2));

  /// Nett price typed: the discount follows, so the unit price stays as printed.
  void _nettChanged() {
    final unit = _unitValue;
    final nett = _nettValue;
    setState(() {
      if (unit != null && unit > 0 && nett != null) {
        _disc.text = _text(((1 - nett / unit) * 100 * 10000).round() / 10000, 2);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final qty = _qtyValue;
    final unit = _unitValue;
    final disc = _discValue;
    final nett = unit == null ? null : unitNettOf(unit, '%', disc);
    final amount = qty == null || nett == null ? null : roundMoney(qty * nett);
    final printed = widget.item.amount;
    final error = qty == null || qty <= 0
        ? 'Enter the quantity'
        : unit == null
        ? 'Enter the unit price'
        : disc < 0 || disc > 100
        ? 'The discount must be 0 to 100%'
        : null;
    final money = '${widget.currCode} ';

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Check the item', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(widget.product.title, style: const TextStyle(fontWeight: FontWeight.w700)),
            Text(
              [widget.product.productCode, if (widget.product.barcode.isNotEmpty) widget.product.barcode].join(' · '),
              style: TextStyle(color: t.muted, fontSize: 12),
            ),
            const SizedBox(height: 8),
            Text(
              'On the invoice: "${widget.item.label}"'
              '${widget.item.quantity == null ? '' : ' · qty ${formatQuantity(widget.item.quantity!)}'}'
              '${printed == null ? '' : ' · $money${formatAmount(printed)}'}',
              style: TextStyle(color: t.muted, fontSize: 12),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('scan_qty'),
                    controller: _qty,
                    keyboardType: decimalKeyboard,
                    inputFormatters: [decimalInput],
                    decoration: const InputDecoration(labelText: 'Quantity'),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    key: const Key('scan_unit_price'),
                    controller: _unit,
                    keyboardType: decimalKeyboard,
                    inputFormatters: [decimalInput],
                    decoration: InputDecoration(labelText: 'Invoice unit price', prefixText: money),
                    onChanged: (_) => _priceChanged(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('scan_discount'),
                    controller: _disc,
                    keyboardType: decimalKeyboard,
                    inputFormatters: [decimalInput],
                    decoration: const InputDecoration(labelText: 'Discount', suffixText: '%'),
                    onChanged: (_) => _priceChanged(),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    key: const Key('scan_nett'),
                    controller: _nett,
                    keyboardType: decimalKeyboard,
                    inputFormatters: [decimalInput],
                    decoration: InputDecoration(labelText: 'Nett price each', prefixText: money),
                    onChanged: (_) => _nettChanged(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (amount != null)
              Text(
                '${formatQuantity(qty!)} × ${_text(nett, 2)} = $money${formatAmount(amount)}',
                key: const Key('scan_amount'),
                textAlign: TextAlign.end,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            if (amount != null && printed != null && roundMoney(amount - printed) != 0) ...[
              const SizedBox(height: 8),
              BannerCard(
                tone: AppTone.warning,
                icon: Icons.info_outline_rounded,
                title: 'The invoice says $money${formatAmount(printed)} for this line.',
              ),
            ],
            if (error != null) ...[
              const SizedBox(height: 8),
              Text(error, style: TextStyle(color: t.dangerFg, fontSize: 12)),
            ],
            const SizedBox(height: 14),
            FilledButton(
              onPressed: error != null
                  ? null
                  : () => Navigator.of(context).pop<CheckedItem>((qty: qty!, unitPrice: unit!, discountPercent: disc)),
              child: Text(widget.action),
            ),
          ],
        ),
      ),
    );
  }
}
