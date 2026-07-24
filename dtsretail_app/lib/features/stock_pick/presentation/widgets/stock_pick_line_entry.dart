// lib/features/stock_pick/presentation/widgets/stock_pick_line_entry.dart
import 'package:flutter/material.dart';
import '../../domain/entities/stock_pick_line.dart';

class StockPickLineEntry extends StatelessWidget {
  const StockPickLineEntry({
    super.key,
    required this.lines,
    required this.onScanPressed,
    required this.onSearchPressed,
    required this.onQtyChanged,
    required this.onRemove,
  });

  final List<StockPickLine> lines;
  final VoidCallback onScanPressed;
  final VoidCallback onSearchPressed;
  final void Function(int index, double qty) onQtyChanged;
  final void Function(int index) onRemove;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onScanPressed,
                  icon: const Icon(Icons.qr_code_scanner),
                  label: const Text('Scan barcode'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onSearchPressed,
                  icon: const Icon(Icons.search),
                  label: const Text('Search product'),
                ),
              ),
            ],
          ),
        ),
        ...lines.asMap().entries.map((entry) {
          final index = entry.key;
          final line = entry.value;
          return ListTile(
            key: ValueKey('${line.productTypeCode}_${line.productCode}'),
            title: Text(line.productTitle.isEmpty ? line.productCode : line.productTitle),
            subtitle: Text(line.productCode),
            trailing: SizedBox(
              width: 140,
              child: Row(
                children: [
                  Expanded(
                    child: _QtyField(
                      qty: line.qty,
                      onChanged: (qty) => onQtyChanged(index, qty),
                    ),
                  ),
                  IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => onRemove(index)),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

/// Qty input for a single line. Mirrors `BarcodeScanLineEntry`'s `_QtyField`
/// — see that file for the full rationale on why the controller is
/// explicitly re-synced in `didUpdateWidget` rather than relying on
/// `TextFormField`'s `initialValue`.
class _QtyField extends StatefulWidget {
  const _QtyField({required this.qty, required this.onChanged});

  final double qty;
  final ValueChanged<double> onChanged;

  @override
  State<_QtyField> createState() => _QtyFieldState();
}

class _QtyFieldState extends State<_QtyField> {
  late final TextEditingController _controller;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.qty.toString());
  }

  @override
  void didUpdateWidget(covariant _QtyField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.qty != oldWidget.qty && !_focusNode.hasFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_focusNode.hasFocus) {
          _controller.text = widget.qty.toString();
        }
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: _controller,
      focusNode: _focusNode,
      keyboardType: TextInputType.number,
      decoration: const InputDecoration(labelText: 'Qty'),
      onChanged: (value) => widget.onChanged(double.tryParse(value) ?? widget.qty),
    );
  }
}
