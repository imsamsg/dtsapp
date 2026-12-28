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

/// With a sign, so a gain cannot be read as a quantity.
String formatSignedQty(double qty) => '${qty > 0 ? '+' : (qty < 0 ? '−' : '')}${formatQty(qty.abs())}';

/// Short, Excess or Match for one line.
class VarianceLabel extends StatelessWidget {
  const VarianceLabel({super.key, required this.line, this.pill = false});

  final StockCountLine line;
  final bool pill;

  @override
  Widget build(BuildContext context) {
    final units = formatQty((line.variance ?? 0).abs());
    final (label, tone) = switch (varianceOf(line)) {
      null => ('–', AppTone.neutral),
      Variance.short => ('Short $units', AppTone.danger),
      Variance.excess => ('Excess $units', AppTone.warning),
      Variance.match => ('Match', AppTone.success),
    };
    if (pill) return StatusPill(label: label, tone: tone);
    return Text(
      label,
      style: TextStyle(color: toneColors(context, tone).$2, fontSize: 12, fontWeight: FontWeight.w700),
    );
  }
}

/// [VarianceLabel] and the system quantity, on one slim line.
class VarianceBadge extends StatelessWidget {
  const VarianceBadge({super.key, required this.line});

  final StockCountLine line;

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(color: context.tokens.muted, fontSize: 12);
    if (line.variance == null) return Text('System stock not loaded', style: muted);
    return Row(
      children: [
        VarianceLabel(line: line),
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
}
