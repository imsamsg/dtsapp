import 'package:flutter/material.dart';
import '../../app/theme/app_theme.dart';

class EmptyResultsView extends StatelessWidget {
  const EmptyResultsView({super.key, this.icon = Icons.inventory_2_outlined, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: AppColors.neutral.withValues(alpha: 0.6)),
          const SizedBox(height: 12),
          Text(message),
        ],
      ),
    );
  }
}
