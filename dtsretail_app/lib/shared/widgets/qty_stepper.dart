import 'package:flutter/material.dart';
import '../../app/theme/app_theme.dart';

/// Quantity stepper (− value +) for a single document line.
///
/// Rows are keyed by product identity, not list index, so the same field is
/// reused when `qty` changes programmatically (a rescan merging into the
/// existing line bumps the quantity). `TextFormField.initialValue` is applied
/// only once, so this widget owns its controller and re-syncs it in
/// `didUpdateWidget` while unfocused — it never clobbers text the user is
/// actively editing.
class QtyStepper extends StatefulWidget {
  const QtyStepper({super.key, required this.qty, required this.onChanged, this.compact = false});

  final double qty;
  final ValueChanged<double> onChanged;

  /// Smaller, to sit beside the item on one row.
  final bool compact;

  @override
  State<QtyStepper> createState() => _QtyStepperState();
}

class _QtyStepperState extends State<QtyStepper> {
  late final TextEditingController _controller;
  final FocusNode _focusNode = FocusNode();

  /// Whole quantities show without a decimal point.
  static String _format(double qty) => qty % 1 == 0 ? qty.toStringAsFixed(0) : qty.toString();

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: _format(widget.qty));
  }

  @override
  void didUpdateWidget(covariant QtyStepper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.qty != oldWidget.qty && !_focusNode.hasFocus) {
      // Deferred: assigning the controller text during build would call
      // setState on ancestors that are still building.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_focusNode.hasFocus) {
          _controller.text = _format(widget.qty);
        }
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final buttonSize = widget.compact ? const BoxConstraints.tightFor(width: 40, height: 40) : null;
    final buttonPadding = widget.compact ? EdgeInsets.zero : null;
    final iconSize = widget.compact ? 20.0 : null;
    final buttonStyle = widget.compact
        ? IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap)
        : null;
    return Container(
      decoration: BoxDecoration(
        color: t.tint,
        borderRadius: BorderRadius.circular(AppRadii.control),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Decrease quantity',
            constraints: buttonSize,
            padding: buttonPadding,
            iconSize: iconSize,
            style: buttonStyle,
            icon: Icon(Icons.remove_rounded, color: t.primary),
            onPressed: widget.qty <= 0 ? null : () => widget.onChanged(widget.qty - 1),
          ),
          Expanded(
            child: TextFormField(
              controller: _controller,
              focusNode: _focusNode,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: widget.compact ? 15 : 18, fontWeight: FontWeight.w700),
              decoration: InputDecoration(
                filled: false,
                contentPadding: widget.compact ? const EdgeInsets.symmetric(vertical: 8) : null,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                isDense: true,
              ),
              onChanged: (value) => widget.onChanged(double.tryParse(value) ?? widget.qty),
            ),
          ),
          IconButton(
            tooltip: 'Increase quantity',
            constraints: buttonSize,
            padding: buttonPadding,
            iconSize: iconSize,
            style: buttonStyle,
            icon: Icon(Icons.add_rounded, color: t.primary),
            onPressed: () => widget.onChanged(widget.qty + 1),
          ),
        ],
      ),
    );
  }
}
