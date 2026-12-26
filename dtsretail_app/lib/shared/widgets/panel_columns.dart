import 'package:flutter/material.dart';

/// Panels in one column on a phone and in two on a bigger screen.
class PanelColumns extends StatelessWidget {
  const PanelColumns({super.key, required this.left, required this.right, this.gap = 12});

  final List<Widget> left;
  final List<Widget> right;
  final double gap;

  static const twoColumnWidth = 640.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < twoColumnWidth) return _column([...left, ...right]);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _column(left)),
            const SizedBox(width: 16),
            Expanded(child: _column(right)),
          ],
        );
      },
    );
  }

  Widget _column(List<Widget> panels) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (index, panel) in panels.indexed) ...[if (index > 0) SizedBox(height: gap), panel],
    ],
  );
}
