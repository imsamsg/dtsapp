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
  const QtyStepper({super.key, required this.qty, required this.onChanged, this.onTint = false, this.min = 0});

  final double qty;
  final ValueChanged<double> onChanged;

  /// The least it goes down to or accepts.
  final double min;

  /// Lighter, for a row that is tinted itself.
  final bool onTint;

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
    _focusNode.addListener(_onFocusChanged);
  }

  /// Typing replaces the number. Leaving puts back the quantity in use, so an
  /// emptied box never hides it.
  void _onFocusChanged() {
    if (_focusNode.hasFocus) {
      _controller.selection = TextSelection(baseOffset: 0, extentOffset: _controller.text.length);
    } else {
      _controller.text = _format(widget.qty);
    }
  }

  void _onTyped(String value) {
    final qty = double.tryParse(value);
    if (qty != null && qty.isFinite && qty >= widget.min) widget.onChanged(qty);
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
    // Out of the Tab order, so Tab goes from one quantity to the next.
    Widget button(String tooltip, IconData icon, VoidCallback? onPressed) => ExcludeFocus(
      child: IconButton(
        tooltip: tooltip,
        constraints: const BoxConstraints.tightFor(width: 44, height: 44),
        padding: EdgeInsets.zero,
        iconSize: 20,
        style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
        icon: Icon(icon, color: t.primary),
        onPressed: onPressed,
      ),
    );
    return Container(
      width: 136,
      decoration: BoxDecoration(
        color: widget.onTint ? t.surface : t.tint,
        borderRadius: BorderRadius.circular(AppRadii.control),
      ),
      child: Row(
        children: [
          button(
            'Decrease quantity',
            Icons.remove_rounded,
            widget.qty <= widget.min
                ? null
                : () => widget.onChanged(widget.qty - 1 > widget.min ? widget.qty - 1 : widget.min),
          ),
          Expanded(
            child: TextFormField(
              controller: _controller,
              focusNode: _focusNode,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              decoration: const InputDecoration(
                filled: false,
                contentPadding: EdgeInsets.symmetric(vertical: 10),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                isDense: true,
              ),
              onChanged: _onTyped,
            ),
          ),
          button('Increase quantity', Icons.add_rounded, () => widget.onChanged(widget.qty + 1)),
        ],
      ),
    );
  }
}
