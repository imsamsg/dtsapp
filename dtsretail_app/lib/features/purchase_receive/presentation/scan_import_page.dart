import 'package:flutter/material.dart';
import '../../../app/theme/app_theme.dart';
import '../../../shared/widgets/app_components.dart';
import '../../../shared/widgets/app_page_scaffold.dart';
import '../../../shared/widgets/grouped_list.dart';
import '../../../shared/widgets/record_row.dart';
import '../../pos_shift/presentation/shift_format.dart';
import '../domain/scanned_invoice.dart';
import 'scan_item_sheet.dart';

/// Adds one checked line to the receipt. Returns null when it was added, or
/// what stopped it.
typedef AddScannedLine = Future<String?> Function(ScannedItem item, ScanProduct product, CheckedItem checked);

/// Lets the user say which product a line is; returns it, or null.
typedef PickScannedProduct = Future<ScanProduct?> Function(BuildContext context, ScannedItem item, InvoicePrice price);

/// What was chosen and added, kept by the receipt so the page can be left
/// and opened again.
class ScanImportProgress {
  final Map<int, ScanProduct> chosen = {};
  final Set<int> added = {};
  final Map<int, String> problems = {};
}

enum ScanLineState { matched, choose, notFound, incomplete, added }

/// Where a scanned line stands, before or after it is added.
ScanLineState scanLineState(ScannedItem item, {required bool added, ScanProduct? chosen}) {
  if (added) return ScanLineState.added;
  if (chosen == null && item.products.isEmpty) return ScanLineState.notFound;
  if (chosen == null && item.products.length > 1) return ScanLineState.choose;
  final price = item.price;
  if ((item.quantity ?? 0) <= 0 || price.unitPrice == null) return ScanLineState.incomplete;
  return ScanLineState.matched;
}

/// Import all only when every line still to add is one exact product with a
/// quantity and a price read. Anything else is checked line by line.
bool canImportAll(List<ScanLineState> states) =>
    states.any((s) => s == ScanLineState.matched) &&
    states.every((s) => s == ScanLineState.matched || s == ScanLineState.added);

/// The item lines read from a supplier invoice. Each is matched by SKU or
/// barcode; the user checks a line and adds it, or adds every line at once
/// when all of them matched exactly.
class ScanImportPage extends StatefulWidget {
  const ScanImportPage({
    super.key,
    required this.invoice,
    required this.currCode,
    required this.supplierName,
    required this.onAdd,
    required this.onPick,
    required this.progress,
    this.vendorWarning,
  });

  final ScanImportProgress progress;

  final ScannedInvoice invoice;
  final String currCode;
  final String supplierName;
  final AddScannedLine onAdd;
  final PickScannedProduct onPick;

  /// Shown when the name on the invoice looks like another supplier.
  final String? vendorWarning;

  @override
  State<ScanImportPage> createState() => _ScanImportPageState();
}

class _ScanImportPageState extends State<ScanImportPage> {
  late final List<ScannedItem> _items = widget.invoice.lines;
  late final _chosen = widget.progress.chosen;
  late final _added = widget.progress.added;
  late final _problems = widget.progress.problems;
  bool _busy = false;

  ScanProduct? _productOf(int i) => _chosen[i] ?? (_items[i].isExactMatch ? _items[i].products.single : null);

  ScanLineState _state(int i) => scanLineState(_items[i], added: _added.contains(i), chosen: _chosen[i]);

  Future<bool> _add(int i, ScanProduct product, CheckedItem checked) async {
    setState(() => _busy = true);
    try {
      final problem = await widget.onAdd(_items[i], product, checked);
      if (!mounted) return false;
      setState(() {
        if (problem == null) {
          _added.add(i);
          _problems.remove(i);
        } else {
          _problems[i] = problem;
        }
      });
      return problem == null;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _open(int i) async {
    final item = _items[i];
    if (_added.contains(i)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Already added. Change it on the receipt.')),
      );
      return;
    }
    var product = _productOf(i);
    if (product == null) {
      product = await widget.onPick(context, item, item.price);
      if (product == null || !mounted) return;
      setState(() => _chosen[i] = product!);
    }
    final checked = await showModalBottomSheet<CheckedItem>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ScanItemSheet(item: item, product: product!, currCode: widget.currCode),
    );
    if (checked == null || !mounted) return;
    await _add(i, product, checked);
  }

  Future<void> _importAll() async {
    var added = 0;
    for (var i = 0; i < _items.length; i++) {
      if (_state(i) != ScanLineState.matched || !mounted) continue;
      final item = _items[i];
      final price = item.price;
      final ok = await _add(i, _productOf(i)!, (
        qty: item.quantity!,
        unitPrice: price.unitPrice!,
        discountPercent: price.discountPercent,
      ));
      if (ok) added++;
    }
    if (!mounted) return;
    final left = _items.length - _added.length;
    if (left == 0) {
      Navigator.of(context).pop();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Added $added. $left ${left == 1 ? 'line needs' : 'lines need'} a look.')),
      );
    }
  }

  (String, AppTone) _pill(ScanLineState s) => switch (s) {
    ScanLineState.added => ('Added', AppTone.success),
    ScanLineState.matched => ('Matched', AppTone.info),
    ScanLineState.choose => ('Choose', AppTone.warning),
    ScanLineState.incomplete => ('Check', AppTone.warning),
    ScanLineState.notFound => ('Not found', AppTone.danger),
  };

  String _subtitle(int i, ScanLineState s) {
    final item = _items[i];
    final product = _productOf(i);
    return switch (s) {
      ScanLineState.choose => '${item.products.length} products have ${item.code}',
      ScanLineState.notFound => item.code.isEmpty ? 'No code read' : 'No product has ${item.code}',
      ScanLineState.incomplete when (item.quantity ?? 0) <= 0 => '${product!.title} · quantity not read',
      ScanLineState.incomplete => '${product!.title} · price not read',
      _ => [product!.title, product.productCode].join(' · '),
    };
  }

  String _value(ScannedItem item) {
    final qty = item.quantity;
    final nett = item.price.nett;
    if (qty == null && item.amount == null) return '';
    final amount = item.amount ?? (qty != null && nett != null ? qty * nett : null);
    return [
      if (qty != null) 'Qty ${formatQuantity(qty)}',
      if (amount != null) formatAmount(amount),
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final inv = widget.invoice;
    final states = [for (var i = 0; i < _items.length; i++) _state(i)];
    final importAll = canImportAll(states);
    final toAdd = states.where((s) => s == ScanLineState.matched).length;
    final toCheck = states.where((s) => s != ScanLineState.matched && s != ScanLineState.added).length;
    final readTotal = _items.fold<double>(0, (sum, l) => sum + (l.amount ?? 0));
    return Scaffold(
      appBar: AppBar(title: const Text('Invoice lines')),
      body: AbsorbPointer(
        absorbing: _busy,
        child: GroupedListView(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 20),
          header: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.supplierName, style: const TextStyle(fontWeight: FontWeight.w700)),
                    if (inv.vendorName.isNotEmpty && inv.vendorName.toUpperCase() != widget.supplierName.toUpperCase())
                      Text('On the invoice: ${inv.vendorName}', style: TextStyle(color: t.muted, fontSize: 12)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (inv.invoiceNo.isNotEmpty) StatusPill(label: 'Invoice ${inv.invoiceNo}'),
                        StatusPill(label: '${_items.length} lines'),
                        StatusPill(key: const Key('scan_read_total'), label: 'Lines ${widget.currCode} ${formatAmount(readTotal)}'),
                        if (inv.subtotal != null) StatusPill(label: 'Subtotal ${formatAmount(inv.subtotal!)}'),
                      ],
                    ),
                  ],
                ),
              ),
              if (widget.vendorWarning != null) ...[
                const SizedBox(height: 8),
                BannerCard(tone: AppTone.warning, icon: Icons.storefront_outlined, title: widget.vendorWarning!),
              ],
              const SizedBox(height: 8),
              BannerCard(
                key: const Key('scan_import_note'),
                tone: importAll ? AppTone.success : AppTone.info,
                icon: importAll ? Icons.done_all_rounded : Icons.touch_app_outlined,
                title: importAll
                    ? 'Every line matched one product. Import all adds them at the invoice price.'
                    : toCheck == 0
                    ? 'All lines are added.'
                    : '$toCheck ${toCheck == 1 ? 'line needs' : 'lines need'} a look. Tap a line to check the quantity and price, and choose the product.',
              ),
              const SizedBox(height: 8),
            ],
          ),
          itemCount: _items.length,
          itemBuilder: (context, i, place) {
            final s = states[i];
            final (label, tone) = _pill(s);
            final problem = _problems[i];
            return RecordRow(
              key: Key('scan_line_$i'),
              title: _items[i].label,
              subtitle: _subtitle(i, s),
              value: _value(_items[i]),
              place: place,
              status: StatusPill(label: label, tone: tone),
              note: problem == null ? null : Text(problem, style: TextStyle(color: t.dangerFg, fontSize: 12)),
              onTap: () => _open(i),
            );
          },
        ),
      ),
      bottomNavigationBar: BottomActions(
        children: [
          FilledButton.icon(
            key: const Key('scan_import_all'),
            onPressed: importAll && !_busy ? _importAll : null,
            icon: const Icon(Icons.playlist_add_check_rounded),
            label: Text(toAdd > 0 ? 'Import all ($toAdd)' : 'Import all'),
          ),
          TintedButton(label: 'Done', onPressed: _busy ? null : () => Navigator.of(context).pop()),
        ],
      ),
    );
  }
}
