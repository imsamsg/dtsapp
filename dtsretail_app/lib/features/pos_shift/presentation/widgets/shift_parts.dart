import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/widgets/app_components.dart';

/// Digits of equal width, so amounts line up in a column.
const tabularFigures = [FontFeature.tabularFigures()];

/// Compact titled card used by every section of the shift summary.
class ShiftSection extends StatefulWidget {
  const ShiftSection({
    super.key,
    required this.icon,
    required this.title,
    required this.children,
    this.trailing,
    this.canFold = false,
  });

  final IconData icon;
  final String title;
  final Widget? trailing;
  final List<Widget> children;

  /// Lets the user close the section to its title.
  final bool canFold;

  @override
  State<ShiftSection> createState() => _ShiftSectionState();
}

class _ShiftSectionState extends State<ShiftSection> {
  bool _open = true;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final title = Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
      child: Row(
        children: [
          Icon(widget.icon, size: 18, color: t.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(widget.title, style: Theme.of(context).textTheme.titleSmall)),
          ?widget.trailing,
          if (widget.canFold) Icon(_open ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: t.muted),
        ],
      ),
    );
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.canFold)
            Semantics(
              button: true,
              expanded: _open,
              child: InkWell(
                onTap: () => setState(() => _open = !_open),
                child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 44), child: title),
              ),
            )
          else
            title,
          if (_open)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: widget.children),
            ),
        ],
      ),
    );
  }
}

/// Label on the left, amount right-aligned so a column of rows shares one edge.
class AmountRow extends StatelessWidget {
  const AmountRow(this.label, this.value, {super.key, this.emphasized = false, this.valueColor});

  final String label;
  final String value;
  final bool emphasized;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: emphasized ? t.text : t.muted,
                fontSize: 13,
                fontWeight: emphasized ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              color: valueColor ?? t.text,
              fontSize: emphasized ? 15 : 13,
              fontWeight: emphasized ? FontWeight.w700 : FontWeight.w600,
              fontFeatures: tabularFigures,
            ),
          ),
        ],
      ),
    );
  }
}

class ShiftRule extends StatelessWidget {
  const ShiftRule({super.key});

  @override
  Widget build(BuildContext context) => const Padding(padding: EdgeInsets.symmetric(vertical: 6), child: Divider());
}
