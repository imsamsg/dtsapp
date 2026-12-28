import 'package:flutter/material.dart';
import '../../app/theme/app_theme.dart';

/// Short message over the bottom of the screen. It replaces the one showing,
/// so adding items quickly never builds a queue. [bottom] keeps it clear of
/// the page's own bottom bar.
void showAppToast(
  BuildContext context, {
  required String title,
  required String message,
  IconData icon = Icons.check_circle_rounded,
  VoidCallback? onUndo,
  double bottom = 12,
}) {
  final messenger = ScaffoldMessenger.of(context)..removeCurrentSnackBar();
  final t = context.tokens;
  messenger.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      duration: Duration(milliseconds: onUndo == null ? 1600 : 4000),
      margin: EdgeInsets.fromLTRB(12, 0, 12, bottom),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      content: Row(
        children: [
          Icon(icon, size: 22, color: t.bg),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(color: t.bg, fontSize: 13, fontWeight: FontWeight.w700),
                ),
                Text(
                  message,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: t.bg.withValues(alpha: .8), fontSize: 12),
                ),
              ],
            ),
          ),
          if (onUndo != null)
            TextButton(
              style: TextButton.styleFrom(foregroundColor: t.bg),
              onPressed: () {
                messenger.hideCurrentSnackBar();
                onUndo();
              },
              child: const Text('Undo', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
        ],
      ),
    ),
  );
}
