import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/widgets/app_components.dart';

/// The real stock-count lifecycle is OPEN -> APPROVED -> UPDATED -> POSTED (confirmed
/// against StockCountServiceImpl.java) — no "Closed" state; that belongs to
/// the separate Stock Pick module. Any other value falls back to neutral
/// rather than crashing, since `status` is a raw backend string, not an enum.
Color stockCountStatusColor(String status) {
  switch (status) {
    case 'OPEN':
      return AppColors.primary;
    case 'APPROVED':
      return AppColors.accent;
    case 'POSTED':
      return AppColors.neutral;
    default:
      return AppColors.neutral;
  }
}

AppTone stockCountStatusTone(String status) => switch (status) {
  'OPEN' => AppTone.info,
  'APPROVED' => AppTone.warning,
  'UPDATED' || 'POSTED' => AppTone.success,
  _ => AppTone.neutral,
};

class StockCountStatusChip extends StatelessWidget {
  const StockCountStatusChip({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) =>
      StatusPill(label: statusText(status), tone: stockCountStatusTone(status));
}
