import 'package:flutter/material.dart';
import '../../../shared/widgets/app_components.dart';
import '../domain/receive_models.dart';

typedef ReceiveChoice = ({String warehouse, double gstRate});

/// Totals and destination, confirmed before stock moves.
class ReceiveReviewSheet extends StatefulWidget {
  const ReceiveReviewSheet({
    super.key,
    required this.lines,
    required this.received,
    required this.currCode,
    required this.initialRate,
    required this.initialWarehouse,
    required this.pickWarehouse,
  });

  final List<PoLine> lines;
  final Map<String, double> received;
  final String currCode;
  final double initialRate;
  final String? initialWarehouse;
  final Future<String?> Function(String? current) pickWarehouse;

  @override
  State<ReceiveReviewSheet> createState() => _ReceiveReviewSheetState();
}

class _ReceiveReviewSheetState extends State<ReceiveReviewSheet> {
  late String? _warehouse = widget.initialWarehouse;
  late final _rate = TextEditingController(text: '${widget.initialRate}');

  @override
  void dispose() {
    _rate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rate = double.tryParse(_rate.text.trim());
    final totals = ReceiveTotals(widget.lines, widget.received, rate ?? 0);
    final units = totals.items.fold<double>(0, (sum, l) => sum + widget.received[l.key]!);
    final money = '${widget.currCode} ';

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Review receipt', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              KeyValueRow('Lines', '${totals.items.length}'),
              KeyValueRow('Units', units.toStringAsFixed(0)),
              KeyValueRow('Goods', '$money${totals.amount.toStringAsFixed(2)}'),
              KeyValueRow('GST', '$money${totals.gst.toStringAsFixed(2)}'),
              KeyValueRow('Total', '$money${(totals.amount + totals.gst).toStringAsFixed(2)}'),
              const SizedBox(height: 10),
              TextField(
                controller: _rate,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'GST %',
                  errorText: rate == null || rate < 0 ? 'Enter a number, 0 or more' : null,
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () async {
                  final code = await widget.pickWarehouse(_warehouse);
                  if (code != null && mounted) setState(() => _warehouse = code);
                },
                icon: const Icon(Icons.warehouse_outlined),
                label: Text(_warehouse == null ? 'Choose warehouse' : 'Into $_warehouse'),
              ),
              const SizedBox(height: 10),
              const BannerCard(
                tone: AppTone.warning,
                icon: Icons.warning_amber_rounded,
                title: 'This adds the stock. It cannot be undone from the app. Freight and other charges are not included.',
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _warehouse == null || rate == null || rate < 0
                    ? null
                    : () => Navigator.of(context).pop((warehouse: _warehouse!, gstRate: rate)),
                child: const Text('Receive & update stock'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
