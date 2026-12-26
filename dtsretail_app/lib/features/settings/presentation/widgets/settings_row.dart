import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';

/// One line in a settings card: icon tile, label, value and an arrow when it opens something.
class SettingsRow extends StatelessWidget {
  const SettingsRow({super.key, required this.icon, required this.title, required this.value, this.onTap, this.trailing});

  final IconData icon;
  final String title;
  final String value;
  final VoidCallback? onTap;

  /// In place of the arrow.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: t.tint, borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, size: 22, color: t.primary),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(value, style: TextStyle(color: t.muted, fontSize: 12.5)),
                ],
              ),
            ),
            if (trailing case final trailing?)
              trailing
            else if (onTap != null)
              Icon(Icons.chevron_right_rounded, color: t.muted),
          ],
        ),
      ),
    );
  }
}
