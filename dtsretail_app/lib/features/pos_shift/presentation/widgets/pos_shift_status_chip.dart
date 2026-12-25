import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/widgets/app_components.dart';

Color posShiftStatusColor(bool isOpen) => isOpen ? AppColors.primary : AppColors.neutral;

class PosShiftStatusChip extends StatelessWidget {
  const PosShiftStatusChip({super.key, required this.isOpen});

  final bool isOpen;

  @override
  Widget build(BuildContext context) => StatusPill(
    label: isOpen ? 'OPEN' : 'CLOSED',
    tone: isOpen ? AppTone.info : AppTone.success,
  );
}
