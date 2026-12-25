import 'package:flutter/material.dart';
import '../../app/theme/app_theme.dart';
import 'app_components.dart';

/// List row used by stock counts, stock picks and POS shifts: id + status pill,
/// a headline, a divider and a footer with a trailing value and chevron.
class RecordCard extends StatelessWidget {
  const RecordCard({
    super.key,
    required this.id,
    required this.status,
    required this.headline,
    required this.footer,
    required this.onTap,
    this.trailing,
    this.trailingColor,
    this.headlineSize = 15,
  });

  final String id;
  final Widget status;
  final String headline;
  final String footer;
  final String? trailing;
  final Color? trailingColor;
  final double headlineSize;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      child: AppCard(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    id,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                status,
              ],
            ),
            const SizedBox(height: 10),
            Text(
              headline,
              style: TextStyle(
                fontSize: headlineSize,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Divider(color: t.border),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    footer,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: t.muted, fontSize: 13),
                  ),
                ),
                if (trailing != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Text(
                      trailing!,
                      style: TextStyle(
                        color: trailingColor ?? t.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                Icon(Icons.chevron_right_rounded, color: t.muted),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
