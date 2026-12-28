import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/widgets/app_components.dart';

Color stockPickStatusColor(String status) {
  switch (status) {
    case 'OPEN':
      return AppColors.primary;
    case 'APPROVED':
      return AppColors.accent;
    case 'CLOSED':
      return AppColors.neutral;
    default:
      return AppColors.neutral;
  }
}

AppTone stockPickStatusTone(String status) => switch (status) {
  'OPEN' => AppTone.info,
  'APPROVED' => AppTone.warning,
  'CLOSED' => AppTone.success,
  _ => AppTone.neutral,
};

class StockPickStatusChip extends StatelessWidget {
  const StockPickStatusChip({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) =>
      StatusPill(label: statusText(status), tone: stockPickStatusTone(status));
}
