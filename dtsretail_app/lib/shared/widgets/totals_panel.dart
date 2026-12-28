import 'package:flutter/material.dart';
import '../../app/theme/app_theme.dart';

/// Warehouse and three running totals above the items of a document. The last
/// total gets the most room.
class TotalsPanel extends StatelessWidget {
  const TotalsPanel({super.key, required this.warehouse, required this.totals});

  final String warehouse;
  final List<({Key key, String label, String value})> totals;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: BoxDecoration(
        gradient: AppColors.brandGradient,
        borderRadius: BorderRadius.circular(AppRadii.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.warehouse_outlined, size: 14, color: Colors.white),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  warehouse,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          IntrinsicHeight(
            child: Row(
              children: [
                for (final (index, total) in totals.indexed) ...[
                  if (index > 0) const _Line(),
                  _Total(
                    key: total.key,
                    label: total.label,
                    value: total.value,
                    flex: index == totals.length - 1 ? 3 : 2,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line();

  @override
  Widget build(BuildContext context) => Container(
    width: 1,
    margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
    color: Colors.white.withValues(alpha: .3),
  );
}

class _Total extends StatelessWidget {
  const _Total({super.key, required this.label, required this.value, required this.flex});

  final String label;
  final String value;
  final int flex;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: flex,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Large amounts shrink instead of being cut off.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: const TextStyle(color: Colors.white, fontSize: 21, height: 1.2, fontWeight: FontWeight.w700),
            ),
          ),
          Text(label, maxLines: 1, style: const TextStyle(color: Colors.white, fontSize: 11)),
        ],
      ),
    );
  }
}
