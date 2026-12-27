import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../../shared/widgets/qty_stepper.dart';
import '../../../pos_shift/presentation/shift_format.dart';
import '../../domain/entities/stock_pick_line.dart';

/// One picked item on a single row, quantity included. Swipe left to remove.
class StockPickLineCard extends StatelessWidget {
  StockPickLineCard({
    required this.line,
    required this.onQtyChanged,
    required this.onRemove,
    this.isLatest = false,
  }) : super(key: ValueKey('${line.productTypeCode}_${line.productCode}'));

  final StockPickLine line;
  final ValueChanged<double> onQtyChanged;
  final VoidCallback onRemove;

  /// Outlines the item that was added last.
  final bool isLatest;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      container: true,
      customSemanticsActions: {const CustomSemanticsAction(label: 'Remove'): onRemove},
      child: Dismissible(
        key: ValueKey('swipe_${line.productTypeCode}_${line.productCode}'),
        direction: DismissDirection.endToStart,
        background: const _RemoveBackground(),
        onDismissed: (_) => onRemove(),
        child: AppCard(
          selected: isLatest,
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      line.productTitle.isEmpty ? line.productCode : line.productTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14, height: 1.25, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text.rich(
                      TextSpan(
                        children: [
                          if (isLatest)
                            TextSpan(
                              text: 'Just added · ',
                              style: TextStyle(color: t.primary, fontWeight: FontWeight.w700),
                            ),
                          TextSpan(text: '${formatMoney(line.priceWithGst)} · ${line.productCode}'),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: t.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(width: 124, child: QtyStepper(qty: line.qty, onChanged: onQtyChanged, compact: true)),
            ],
          ),
        ),
      ),
    );
  }
}

class _RemoveBackground extends StatelessWidget {
  const _RemoveBackground();

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = toneColors(context, AppTone.danger);
    return Container(
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: 20),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadii.card)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Remove', style: TextStyle(color: fg, fontWeight: FontWeight.w700)),
          const SizedBox(width: 8),
          Icon(Icons.delete_outline_rounded, color: fg),
        ],
      ),
    );
  }
}
