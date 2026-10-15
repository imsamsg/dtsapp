import 'package:flutter/material.dart';
import '../../app/theme/app_theme.dart';
import 'app_components.dart';

/// Centered Figma-style status view: tinted icon tile, optional bold [title],
/// grey [message] and optional stacked [actions].
class EmptyResultsView extends StatelessWidget {
  const EmptyResultsView({
    super.key,
    this.icon = Icons.inventory_2_outlined,
    required this.message,
    this.title,
    this.tone = AppTone.info,
    this.actions = const [],
  });

  final IconData icon;
  final String message;
  final String? title;
  final AppTone tone;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final (bg, fg) = toneColors(context, tone);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(28),
              ),
              child: Icon(icon, size: 40, color: fg),
            ),
            const SizedBox(height: 20),
            if (title != null) ...[
              Text(
                title!,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
            ],
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: title == null ? t.text : t.muted,
                fontSize: 15,
                height: 1.5,
              ),
            ),
            for (final action in actions) ...[
              const SizedBox(height: 12),
              action,
            ],
          ],
        ),
      ),
    );
  }
}
