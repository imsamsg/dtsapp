import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../domain/app_notification.dart';

class NotificationCard extends StatelessWidget {
  const NotificationCard({super.key, required this.item, required this.onTap, required this.onToggleRead});

  final AppNotification item;
  final VoidCallback onTap;
  final VoidCallback onToggleRead;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final (icon, tone) = _look;
    final (bg, fg) = toneColors(context, tone);
    final chips = _chips;
    final time = item.happenedAt;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(12, 8, 0, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            margin: const EdgeInsets.only(top: 2),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, size: 17, color: fg),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 14, fontWeight: item.isRead ? FontWeight.w600 : FontWeight.w800),
                      ),
                    ),
                    if (time != null)
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Text(
                          formatNotificationTime(time, short: true),
                          style: TextStyle(color: t.muted, fontSize: 11.5),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  _detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: t.muted, fontSize: 12.5),
                ),
                if (chips.isNotEmpty) ...[const SizedBox(height: 6), Wrap(spacing: 6, runSpacing: 4, children: chips)],
              ],
            ),
          ),
          IconButton(
            tooltip: item.isRead ? 'Mark as unread' : 'Mark as read',
            onPressed: onToggleRead,
            constraints: const BoxConstraints.tightFor(width: 40, height: 36),
            padding: EdgeInsets.zero,
            icon: Icon(
              item.isRead ? Icons.circle_outlined : Icons.circle,
              size: 10,
              color: item.isRead ? t.muted : t.primary,
            ),
          ),
        ],
      ),
    );
  }

  (IconData, AppTone) get _look => switch (item.type) {
    shiftOpened => (Icons.lock_open_rounded, AppTone.success),
    shiftClosed => (Icons.lock_outline_rounded, (item.variance ?? 0) == 0 ? AppTone.info : AppTone.warning),
    _ => (Icons.notifications_none_rounded, AppTone.info),
  };

  /// The server's sentence repeats the chips, so a shift shows who, where and
  /// which one instead.
  String get _detail {
    if (!item.isShift || _chips.isEmpty) return item.message;
    final operator = item.text('operatorName').isEmpty ? item.text('operatorId') : item.text('operatorName');
    final branch = item.text('branchName').isEmpty ? item.text('branchId') : item.text('branchName');
    final shiftNo = item.shift?.shiftNo;
    final parts = [operator, branch, if (shiftNo != null) '#$shiftNo'].where((part) => part.isNotEmpty);
    return parts.isEmpty ? item.message : parts.join(' · ');
  }

  List<Widget> get _chips {
    String money(double value) => '${item.text('currency')} ${NumberFormat('#,##0.00').format(value.abs())}'.trim();
    return [
      if (item.type == shiftOpened)
        if (item.openingAmount case final opening?) StatusPill(label: 'Opening cash ${money(opening)}'),
      if (item.type == shiftClosed) ...[
        if (item.totalSales case final sales?)
          StatusPill(label: 'Sales ${sales < 0 ? '-' : ''}${money(sales)}', tone: AppTone.info),
        if (item.variance case final variance?)
          variance == 0
              ? const StatusPill(label: 'Balanced', tone: AppTone.success)
              : StatusPill(label: '${variance < 0 ? 'Short' : 'Over'} ${money(variance)}', tone: AppTone.warning),
      ],
    ];
  }
}

/// [short] drops "Today, " so it fits beside the title.
String formatNotificationTime(DateTime time, {DateTime? now, bool short = false}) {
  final today = now ?? DateTime.now();
  final clock = DateFormat('h:mm a').format(time);
  bool isDay(DateTime day) => time.year == day.year && time.month == day.month && time.day == day.day;
  if (isDay(today)) return short ? clock : 'Today, $clock';
  if (isDay(DateTime(today.year, today.month, today.day - 1))) return 'Yesterday, $clock';
  return '${DateFormat(time.year == today.year ? 'd MMM' : 'd MMM yyyy').format(time)}, $clock';
}
