import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_theme.dart';
import '../providers/product_insights_providers.dart';

/// A cost or supplier price, replaced by a lock unless the user may see it.
/// Stays locked while the permission is loading or could not be read.
class CostText extends ConsumerWidget {
  const CostText(this.value, {super.key, this.style});

  final String value;
  final TextStyle? style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(canViewCostProvider).valueOrNull ?? false) {
      return Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: style);
    }
    final t = context.tokens;
    return Tooltip(
      message: 'You do not have permission to see this price',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.lock_outline_rounded, size: 14, color: t.muted),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              'Locked',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: t.muted, fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
