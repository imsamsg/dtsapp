import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../domain/entities/pos_shift.dart';
import '../shift_format.dart';
import 'pos_shift_status_chip.dart';
import 'shift_parts.dart';

/// Who, how much, and when: the shift at a glance.
class ShiftHeroCard extends StatelessWidget {
  const ShiftHeroCard({super.key, required this.shift});

  final PosShift shift;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final name = shift.termName ?? shift.terminalId;
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        'Terminal ${shift.terminalId}',
                        if (shift.posOperatorId?.isNotEmpty ?? false) shift.posOperatorId!,
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: t.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              PosShiftStatusChip(isOpen: shift.isOpen),
            ],
          ),
          const SizedBox(height: 12),
          Text('Total sales', style: TextStyle(color: t.muted, fontSize: 12, fontWeight: FontWeight.w500)),
          const SizedBox(height: 2),
          Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    formatMoney(shift.totalSales),
                    style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, height: 1.15),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              DrawerVariancePill(shift: shift),
            ],
          ),
          if (shift.targetAmount > 0) ...[
            const SizedBox(height: 10),
            _TargetProgress(sales: shift.totalSales, target: shift.targetAmount),
          ],
          const SizedBox(height: 12),
          _ShiftTimes(shift: shift),
        ],
      ),
    );
  }
}

/// The drawer is only counted at close, so an open shift has no variance yet.
class DrawerVariancePill extends StatelessWidget {
  const DrawerVariancePill({super.key, required this.shift});

  final PosShift shift;

  @override
  Widget build(BuildContext context) {
    if (shift.isOpen) return const StatusPill(label: 'Drawer not counted');
    final variance = shift.amountVariance;
    if (variance.abs() < .005) return const StatusPill(label: 'Drawer balanced', tone: AppTone.success);
    return StatusPill(
      label: '${formatMoney(variance.abs())} ${variance < 0 ? 'short' : 'over'}',
      tone: variance < 0 ? AppTone.danger : AppTone.warning,
    );
  }
}

class _TargetProgress extends StatelessWidget {
  const _TargetProgress({required this.sales, required this.target});

  final double sales;
  final double target;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final share = sales / target;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: share.clamp(0, 1).toDouble(),
            minHeight: 6,
            color: t.fill,
            backgroundColor: t.skeleton,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          '${(share * 100).round()}% of ${formatMoney(target)} target',
          style: TextStyle(color: t.muted, fontSize: 12),
        ),
      ],
    );
  }
}

class _ShiftTimes extends StatelessWidget {
  const _ShiftTimes({required this.shift});

  final PosShift shift;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final start = shift.startedAt;
    final end = shift.endedAt;
    final duration = start == null ? null : (end ?? DateTime.now()).difference(start);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: t.bg, borderRadius: BorderRadius.circular(AppRadii.control)),
      child: Row(
        children: [
          Expanded(
            child: _TimeStamp(label: 'Shift start', at: start, fallback: '–'),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Column(
              children: [
                Icon(Icons.arrow_forward_rounded, size: 16, color: t.muted),
                if (duration != null)
                  Text(
                    formatDuration(duration),
                    style: TextStyle(color: t.primary, fontSize: 12, fontWeight: FontWeight.w700),
                  ),
              ],
            ),
          ),
          Expanded(
            child: _TimeStamp(
              label: 'Shift end',
              at: end,
              fallback: shift.isOpen ? 'In progress' : '–',
              alignEnd: true,
            ),
          ),
        ],
      ),
    );
  }
}

class _TimeStamp extends StatelessWidget {
  const _TimeStamp({required this.label, required this.at, required this.fallback, this.alignEnd = false});

  final String label;
  final DateTime? at;
  final String fallback;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final caption = TextStyle(color: t.muted, fontSize: 11, fontWeight: FontWeight.w500);
    return Column(
      crossAxisAlignment: alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Text(label, style: caption),
        const SizedBox(height: 2),
        Text(
          at == null ? fallback : formatClock(at!),
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, fontFeatures: tabularFigures),
        ),
        if (at != null) FittedBox(fit: BoxFit.scaleDown, child: Text(formatDay(at!), style: caption)),
      ],
    );
  }
}
