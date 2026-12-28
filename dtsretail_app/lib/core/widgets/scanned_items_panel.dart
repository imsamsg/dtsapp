import 'package:flutter/material.dart';
import '../../app/theme/app_theme.dart';
import '../../shared/widgets/qty_stepper.dart';

/// A product scanned while the camera stays open.
class ScannedItem {
  const ScannedItem({
    required this.id,
    required this.title,
    required this.detail,
    required this.qty,
    required this.setQty,
  });

  final String id;
  final String title;
  final String detail;
  final double qty;

  /// Saves another quantity on the document and returns the item as it is then.
  final ScannedItem Function(double qty) setQty;
}

/// What came of one scan: the item it counted for, or why it did not.
class ScanOutcome {
  const ScanOutcome.item(ScannedItem this.item) : problem = null;
  const ScanOutcome.problem(String this.problem) : item = null;

  final ScannedItem? item;
  final String? problem;
}

/// Under the camera: what was scanned, newest first, and the way out.
class ScannedItemsPanel extends StatelessWidget {
  const ScannedItemsPanel({
    super.key,
    required this.items,
    required this.scans,
    required this.isBusy,
    required this.problem,
    required this.onQtyChanged,
    required this.onDone,
  });

  final List<ScannedItem> items;
  final int scans;
  final bool isBusy;
  final String? problem;
  final void Function(ScannedItem item, double qty) onQtyChanged;
  final VoidCallback? onDone;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Material(
      color: t.surface,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: Text('Just scanned', style: Theme.of(context).textTheme.titleMedium)),
                  if (isBusy)
                    const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  else
                    Text('$scans ${scans == 1 ? 'scan' : 'scans'}', style: TextStyle(color: t.muted, fontSize: 12)),
                ],
              ),
              if (problem case final problem?)
                Semantics(
                  liveRegion: true,
                  child: Container(
                    margin: const EdgeInsets.only(top: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: t.dangerBg,
                      borderRadius: BorderRadius.circular(AppRadii.control),
                    ),
                    child: Text(
                      problem,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: t.dangerFg, fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              Expanded(
                child: items.isEmpty
                    ? Center(
                        child: SingleChildScrollView(
                          child: Text(
                            'Each scan adds 1. To scan the same barcode again, move away from it first.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: t.muted, fontSize: 13, height: 1.4),
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const Divider(),
                        itemBuilder: (_, index) => _row(context, items[index]),
                      ),
              ),
              const SizedBox(height: 8),
              FilledButton(onPressed: onDone, child: const Text('Done')),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(BuildContext context, ScannedItem item) => Padding(
    key: ValueKey(item.id),
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14, height: 1.25, fontWeight: FontWeight.w700),
              ),
              Text(
                item.detail,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: context.tokens.muted, fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        QtyStepper(qty: item.qty, onChanged: (qty) => onQtyChanged(item, qty)),
      ],
    ),
  );
}
