import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../app/theme/app_theme.dart';
import '../../domain/entities/shift_sales_insights.dart';
import '../shift_format.dart';

/// Sales per hour. Tapping a bar shows its amount and receipt count.
class HourlySalesChart extends StatelessWidget {
  const HourlySalesChart({super.key, required this.hours});

  final List<HourlySales> hours;

  static const _height = 84.0;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final peak = hours.fold(0.0, (max, h) => h.amount > max ? h.amount : max);
    // Labels need about 40px each, which fits seven across a phone.
    final labelEvery = (hours.length / 7).ceil();
    return Column(
      children: [
        SizedBox(
          height: _height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final h in hours)
                Expanded(
                  child: Tooltip(
                    triggerMode: TooltipTriggerMode.tap,
                    message:
                        '${_range(h.hour)}\n${formatMoney(h.amount)} · ${h.bills} ${h.bills == 1 ? 'receipt' : 'receipts'}',
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 24),
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        height: peak <= 0 || h.amount <= 0
                            ? 0
                            : (h.amount / peak * _height).clamp(3, _height).toDouble(),
                        decoration: BoxDecoration(
                          color: t.fill,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Divider(color: t.border),
        const SizedBox(height: 4),
        Row(
          children: [
            for (final (i, h) in hours.indexed)
              Expanded(
                child: i % labelEvery == 0
                    ? SizedBox(
                        height: 14,
                        child: OverflowBox(
                          minWidth: 0,
                          maxWidth: double.infinity,
                          child: Text(
                            DateFormat('h a').format(h.hour),
                            textAlign: TextAlign.center,
                            style: TextStyle(color: t.muted, fontSize: 10),
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
          ],
        ),
      ],
    );
  }

  static String _range(DateTime hour) =>
      '${DateFormat('h a').format(hour)} – ${DateFormat('h a').format(hour.add(const Duration(hours: 1)))}';
}
