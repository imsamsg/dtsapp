import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../domain/entities/stock_count_line.dart';

String formatQty(double qty) => qty.toStringAsFixed(qty % 1 == 0 ? 0 : 1);

enum Variance { short, excess, match }

Variance? varianceOf(StockCountLine line) {
  final v = line.variance;
  if (v == null) return null;
  return v < 0 ? Variance.short : (v > 0 ? Variance.excess : Variance.match);
}

/// System quantity plus the Short / Excess / Match result for one line.
class VarianceBadge extends StatelessWidget {
  const VarianceBadge({super.key, required this.line, this.compact = false});

  final StockCountLine line;

  /// One slim line of text instead of a pill.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(color: context.tokens.muted, fontSize: 12);
    final v = line.variance;
    if (v == null) return Text('System stock not loaded', style: muted);
    final (label, tone) = switch (varianceOf(line)!) {
      Variance.short => ('Short ${formatQty(-v)}', AppTone.danger),
      Variance.excess => ('Excess +${formatQty(v)}', AppTone.warning),
      Variance.match => ('Match', AppTone.success),
    };
    if (compact) {
      return Row(
        children: [
          Text(
            label,
            style: TextStyle(color: toneColors(context, tone).$2, fontSize: 12, fontWeight: FontWeight.w700),
          ),
          Flexible(
            child: Text(
              ' · System ${formatQty(line.compQty!)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: muted,
            ),
          ),
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: Text('System ${formatQty(line.compQty!)}', style: muted)),
        StatusPill(label: label, tone: tone),
      ],
    );
  }
}
