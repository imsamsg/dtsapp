import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';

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

class StockPickStatusChip extends StatelessWidget {
  const StockPickStatusChip({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final color = stockPickStatusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(status, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600)),
    );
  }
}
