import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../domain/entities/stock_count_line.dart';
import 'variance_badge.dart';

/// Last look before stock changes. Pops `true` when the user submits.
class VarianceReviewSheet extends StatelessWidget {
  const VarianceReviewSheet({super.key, required this.lines, required this.warehouse});

  final List<StockCountLine> lines;
  final String warehouse;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final short = lines.where((l) => varianceOf(l) == Variance.short).toList();
    final excess = lines.where((l) => varianceOf(l) == Variance.excess).toList();
    final match = lines.length - short.length - excess.length;
    final differ = [...short, ...excess];
    double units(List<StockCountLine> list) => list.fold(0, (sum, l) => sum + l.variance!.abs());

    Widget stat(String label, int value, String note, Color color) => Expanded(
      child: AppCard(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(color: t.muted, fontSize: 12)),
            Text('$value', style: TextStyle(color: color, fontSize: 24, fontWeight: FontWeight.w700)),
            Text(note, style: TextStyle(color: t.muted, fontSize: 12)),
          ],
        ),
      ),
    );

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Variance review', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            Row(
              children: [
                stat('Short', short.length, '−${formatQty(units(short))} units', t.dangerFg),
                const SizedBox(width: 10),
                stat('Excess', excess.length, '+${formatQty(units(excess))} units', t.warningFg),
                const SizedBox(width: 10),
                stat('Match', match, 'no change', t.successFg),
              ],
            ),
            const SizedBox(height: 12),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final line in differ)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(line.productTitle.isEmpty ? line.productCode : line.productTitle,
                                    style: const TextStyle(fontWeight: FontWeight.w600)),
                                Text('System ${formatQty(line.compQty!)} · counted ${formatQty(line.countQty)}',
                                    style: TextStyle(color: t.muted, fontSize: 12)),
                              ],
                            ),
                          ),
                          Text(
                            '${line.variance! > 0 ? '+' : '−'}${formatQty(line.variance!.abs())}',
                            style: TextStyle(
                              color: line.variance! > 0 ? t.warningFg : t.dangerFg,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            BannerCard(
              tone: differ.isEmpty ? AppTone.success : AppTone.warning,
              icon: differ.isEmpty ? Icons.check_circle_outline_rounded : Icons.warning_amber_rounded,
              title: differ.isEmpty
                  ? 'Everything matches. No stock will change.'
                  : 'Stock in $warehouse changes for ${differ.length} line(s): ${short.length} down, ${excess.length} up. This cannot be undone from the app.',
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Submit & update stock'),
            ),
          ],
        ),
      ),
    );
  }
}
