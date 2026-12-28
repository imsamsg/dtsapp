import 'package:flutter/material.dart';
import '../domain/scan_matching.dart';

/// Creates a product from a scanned row. Pops the new product code.
class NewProductDialog extends StatefulWidget {
  const NewProductDialog({super.key, required this.scanned, required this.create});

  final ScannedLine scanned;
  final Future<String> Function(Map<String, dynamic> product) create;

  @override
  State<NewProductDialog> createState() => _NewProductDialogState();
}

class _NewProductDialogState extends State<NewProductDialog> {
  late final _title = TextEditingController(text: widget.scanned.description);
  late final _barcode = TextEditingController(text: widget.scanned.code);
  late final _cost = TextEditingController(text: widget.scanned.unitPrice?.toStringAsFixed(2) ?? '');
  final _price = TextEditingController();
  // The server only creates these two types.
  String _type = 'BOOK';
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_title, _barcode, _cost, _price]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final cost = double.tryParse(_cost.text.trim());
    final price = double.tryParse(_price.text.trim());
    if (_title.text.trim().isEmpty || cost == null || cost < 0 || price == null || price < 0) {
      setState(() => _error = 'Enter a title, cost and selling price.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final code = await widget.create({
        'productTypeCode': _type,
        'productTitle': _title.text.trim(),
        if (_barcode.text.trim().isNotEmpty) 'productBarcode': _barcode.text.trim(),
        'productCost': cost,
        'productPriceWgst': price,
      });
      if (mounted) Navigator.of(context).pop(code);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = '$error';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const number = TextInputType.numberWithOptions(decimal: true);
    return AlertDialog(
      title: const Text('New product'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'BOOK', label: Text('Book')),
                ButtonSegment(value: 'MAGAZINE', label: Text('Magazine')),
              ],
              selected: {_type},
              onSelectionChanged: (value) => setState(() => _type = value.first),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _title,
              decoration: const InputDecoration(labelText: 'Title'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _barcode,
              decoration: const InputDecoration(labelText: 'Barcode'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _cost,
              keyboardType: number,
              decoration: const InputDecoration(labelText: 'Cost'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _price,
              keyboardType: number,
              decoration: const InputDecoration(labelText: 'Selling price'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.of(context).pop(), child: const Text('Cancel')),
        TextButton(onPressed: _saving ? null : _save, child: Text(_saving ? 'Saving…' : 'Create')),
      ],
    );
  }
}
