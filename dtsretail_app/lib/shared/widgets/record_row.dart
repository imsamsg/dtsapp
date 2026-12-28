import 'package:flutter/material.dart';
import '../../app/theme/app_theme.dart';
import 'grouped_list.dart';

/// One document or shift in a list: what it is on the left, its amount and
/// status on the right.
class RecordRow extends StatelessWidget {
  const RecordRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.place,
    required this.onTap,
    this.status,
    this.note,
  });

  final String title;
  final String subtitle;
  final String value;
  final RowPlace place;
  final VoidCallback onTap;

  /// Under the value.
  final Widget? status;

  /// Extra line under the subtitle, when something needs a look.
  final Widget? note;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return GroupedRow(
      first: place.first,
      last: place.last,
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: t.muted, fontSize: 12),
                ),
                if (note case final note?) ...[const SizedBox(height: 2), note],
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              if (status case final status?) ...[const SizedBox(height: 3), status],
            ],
          ),
          const SizedBox(width: 6),
          Icon(Icons.chevron_right_rounded, size: 20, color: t.muted),
        ],
      ),
    );
  }
}
