import 'package:flutter/material.dart';
import '../../app/theme/app_theme.dart';

typedef PanelTotal = ({Key? key, String label, String value});

/// Running totals above a list, on one slim gradient strip.
class TotalsPanel extends StatelessWidget {
  const TotalsPanel({super.key, required this.totals});

  final List<PanelTotal> totals;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        gradient: AppColors.brandGradient,
        borderRadius: BorderRadius.circular(AppRadii.card),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            for (final (index, total) in totals.indexed) ...[
              if (index > 0)
                Container(
                  width: 1,
                  margin: const EdgeInsets.only(left: 6, right: 12),
                  color: Colors.white.withValues(alpha: .3),
                ),
              _Total(key: total.key, label: total.label, value: total.value),
            ],
          ],
        ),
      ),
    );
  }
}

class _Total extends StatelessWidget {
  const _Total({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Large amounts shrink instead of being cut off.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: const TextStyle(color: Colors.white, fontSize: 19, height: 1.2, fontWeight: FontWeight.w700),
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(label, maxLines: 1, style: const TextStyle(color: Colors.white, fontSize: 12)),
          ),
        ],
      ),
    );
  }
}
