import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';

/// Small icon and caption above a value.
class IconField extends StatelessWidget {
  const IconField({super.key, required this.icon, required this.label, required this.child});

  /// Shows [value], or a dash when it is empty.
  IconField.text({super.key, required this.icon, required this.label, required String value})
    : child = Text(
        value.isEmpty ? '–' : value,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, height: 1.3),
      );

  final IconData icon;
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 14, color: t.muted),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: t.muted, fontSize: 12, fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        child,
      ],
    );
  }
}

/// Lays [children] out two to a row, or one to a row where there is no space.
class TwoColumns extends StatelessWidget {
  const TwoColumns({super.key, required this.children, this.spacing = 14});

  final List<Widget> children;
  final double spacing;

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, constraints) => constraints.maxWidth < 250 ? _single() : _pairs());

  Widget _single() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (index, child) in children.indexed) ...[if (index > 0) SizedBox(height: spacing), child],
    ],
  );

  Widget _pairs() {
    return Column(
      children: [
        for (var i = 0; i < children.length; i += 2) ...[
          if (i > 0) SizedBox(height: spacing),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: children[i]),
              const SizedBox(width: 12),
              Expanded(child: i + 1 < children.length ? children[i + 1] : const SizedBox.shrink()),
            ],
          ),
        ],
      ],
    );
  }
}
