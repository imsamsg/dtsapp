import 'package:flutter/material.dart';
import '../../app/theme/app_theme.dart';

/// [icon] shows in place of [label], which is still read out and shown on a
/// long press. Without an icon the label is written under the value.
typedef PanelTotal = ({Key? key, String label, String value, IconData? icon});

/// Running totals above a list, on one slim gradient strip.
class TotalsPanel extends StatelessWidget {
  const TotalsPanel({super.key, required this.totals});

  final List<PanelTotal> totals;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(gradient: AppColors.brandGradient, borderRadius: BorderRadius.circular(AppRadii.card)),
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
              _Total(key: total.key, label: total.label, value: total.value, icon: total.icon),
            ],
          ],
        ),
      ),
    );
  }
}

class _Total extends StatelessWidget {
  const _Total({super.key, required this.label, required this.value, this.icon});

  final String label;
  final String value;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    if (icon case final icon?) {
      return Expanded(
        child: Tooltip(
          message: label,
          child: Semantics(
            label: '$label $value',
            excludeSemantics: true,
            child: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: .18), shape: BoxShape.circle),
                  child: Icon(icon, size: 16, color: Colors.white),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        value,
                        maxLines: 1,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          height: 1.2,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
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
