import 'package:flutter/material.dart';
import '../../../app/theme/app_theme.dart';
import '../../pos_shift/presentation/shift_format.dart';
import '../domain/receive_models.dart';
import 'charge_sheet.dart';

/// Changes an item's price to what the invoice says. Pops the changed line.
class LinePriceSheet extends StatefulWidget {
  const LinePriceSheet({super.key, required this.line, required this.currCode});

  final ReceiveLine line;
  final String currCode;

  @override
  State<LinePriceSheet> createState() => _LinePriceSheetState();
}

class _LinePriceSheetState extends State<LinePriceSheet> {
  late final _price = TextEditingController(text: _number(widget.line.unitPrice));
  late final _discount = TextEditingController(text: _number(widget.line.discVal));
  late String _discInd = widget.line.discInd;

  /// At least two decimals, and more when the price has them.
  static String _number(double value) {
    final text = value.toStringAsFixed(4);
    return text.endsWith('00') ? text.substring(0, text.length - 2) : text;
  }

  @override
  void dispose() {
    _price.dispose();
    _discount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final price = double.tryParse(_price.text);
    final discount = _discount.text.isEmpty ? 0.0 : double.tryParse(_discount.text);
    final changed = price == null || discount == null
        ? null
        : widget.line.copyWith(unitPrice: price, discInd: _discInd, discVal: discount);
    final valid = changed != null && changed.unitNett >= 0;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Invoice price', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(widget.line.description, style: TextStyle(color: t.muted, fontSize: 13)),
            const SizedBox(height: 16),
            TextField(
              key: const Key('unit_price'),
              controller: _price,
              keyboardType: decimalKeyboard,
              inputFormatters: [decimalInput],
              decoration: InputDecoration(labelText: 'Unit price before GST', prefixText: '${widget.currCode} '),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('discount'),
                    controller: _discount,
                    keyboardType: decimalKeyboard,
                    inputFormatters: [decimalInput],
                    decoration: InputDecoration(
                      labelText: 'Discount',
                      errorText: changed != null && !valid ? 'More than the price' : null,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 10),
                SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: [
                    const ButtonSegment(value: '%', label: Text('%')),
                    ButtonSegment(value: r'$', label: Text(widget.currCode)),
                  ],
                  selected: {_discInd},
                  onSelectionChanged: (value) => setState(() => _discInd = value.first),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (valid)
              Text(
                '${formatQuantity(changed.qty)} × ${_number(changed.unitNett)} = '
                '${widget.currCode} ${formatAmount(changed.amount)}',
                textAlign: TextAlign.end,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: valid ? () => Navigator.of(context).pop(changed) : null,
              child: const Text('Use this price'),
            ),
          ],
        ),
      ),
    );
  }
}
