import 'package:flutter/material.dart';
import '../../../app/theme/app_theme.dart';
import '../domain/receive_models.dart';
import 'order_line_tile.dart';

/// Shown when a scanned item is on more than one open order line. Pops the
/// line the user picked.
class OrderChoiceSheet extends StatelessWidget {
  const OrderChoiceSheet({super.key, required this.lines, required this.currCode, required this.addedKeys});

  final List<PoLine> lines;
  final String currCode;
  final Set<String> addedKeys;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final oneProduct = {for (final l in lines) '${l.prodTypeCode}/${l.prodCode}'}.length == 1;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Which order is this for?', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              oneProduct ? '${lines.first.description} · ${lines.first.prodCode}' : 'More than one item has this code.',
              style: TextStyle(color: t.muted, fontSize: 13),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: lines.length,
                separatorBuilder: (_, _) => Divider(height: 1, color: t.border),
                itemBuilder: (_, index) {
                  final line = lines[index];
                  return OrderLineTile(
                    line: line,
                    currCode: currCode,
                    showProduct: !oneProduct,
                    blockedReason: orderLineBlock(line, currCode: currCode, isAdded: addedKeys.contains(line.key)),
                    onTap: () => Navigator.of(context).pop(line),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
