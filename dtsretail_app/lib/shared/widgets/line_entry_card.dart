import 'package:flutter/material.dart';
import '../../app/theme/app_theme.dart';
import 'app_components.dart';
import 'panel_columns.dart';
import 'qty_stepper.dart';

/// Scan / search buttons plus one card per document line, for the stock count
/// form. Each line is `(title, code, qty)`.
class LineEntryList extends StatelessWidget {
  const LineEntryList({
    super.key,
    required this.lines,
    required this.qtyLabel,
    required this.onScanPressed,
    required this.onSearchPressed,
    required this.onQtyChanged,
    required this.onRemove,
    this.detailBuilder,
    this.isVisible,
  });

  final List<({String key, String title, String code, double qty})> lines;
  final String qtyLabel;
  final VoidCallback onScanPressed;
  final VoidCallback onSearchPressed;
  final void Function(int index, double qty) onQtyChanged;
  final void Function(int index) onRemove;
  final Widget Function(int index)? detailBuilder;
  final bool Function(int index)? isVisible;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      children: [
        AddItemButtons(onScanPressed: onScanPressed, onSearchPressed: onSearchPressed),
        const SizedBox(height: 12),
        CardGrid(
          children: [
            for (var index = 0; index < lines.length; index++)
              if (isVisible?.call(index) ?? true)
                AppCard(
                  key: ValueKey(lines[index].key),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  lines[index].title,
                                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 2),
                                Text(lines[index].code, style: TextStyle(color: t.muted, fontSize: 12)),
                              ],
                            ),
                          ),
                          InkWell(
                            onTap: () => onRemove(index),
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: Column(
                                children: [
                                  Icon(Icons.delete_outline, color: t.text),
                                  const Text('Remove', style: TextStyle(fontSize: 10)),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (detailBuilder != null) ...[
                        const SizedBox(height: 8),
                        detailBuilder!(index),
                      ],
                      const SizedBox(height: 12),
                      Text(qtyLabel, style: TextStyle(color: t.muted, fontSize: 12)),
                      const SizedBox(height: 6),
                      QtyStepper(
                        qty: lines[index].qty,
                        onChanged: (qty) => onQtyChanged(index, qty),
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ],
    );
  }
}

/// The two ways to add an item: scan it or search for it.
class AddItemButtons extends StatelessWidget {
  const AddItemButtons({super.key, required this.onScanPressed, required this.onSearchPressed});

  final VoidCallback onScanPressed;
  final VoidCallback onSearchPressed;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TintedButton(
            label: 'Scan barcode',
            icon: Icons.qr_code_scanner_rounded,
            height: 48,
            onPressed: onScanPressed,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: TintedButton(
            label: 'Search product',
            icon: Icons.playlist_add_rounded,
            height: 48,
            onPressed: onSearchPressed,
          ),
        ),
      ],
    );
  }
}
