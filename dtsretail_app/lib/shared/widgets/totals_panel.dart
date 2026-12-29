import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../app/theme/app_theme.dart';

/// [icon] shows in place of [label], which is still read out and shown on a
/// long press. Without an icon the label is written under the value.
typedef PanelTotal = ({Key? key, String label, String value, IconData? icon});

/// Running totals above a list, on one slim gradient strip.
class TotalsPanel extends StatelessWidget {
  const TotalsPanel({super.key, required this.totals, this.matched = false});

  final List<PanelTotal> totals;

  /// Turns the strip green, for amounts that tally.
  final bool matched;

  static const matchedGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF15803D), Color(0xFF0F766E)],
  );

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      key: matched ? const Key('totals_matched') : null,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOut,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        gradient: matched ? matchedGradient : AppColors.brandGradient,
        borderRadius: BorderRadius.circular(AppRadii.card),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            for (final (index, total) in totals.indexed) ...[
              if (index > 0)
                Container(
                  width: 1,
                  margin: const EdgeInsets.only(left: 6, right: 12),
                  color: Colors.white.withValues(alpha: .3),
                ),
              _Total(key: total.key, label: total.label, value: total.value, icon: total.icon),
            ],
          ],
        ),
      ),
    );
  }
}

class _Total extends StatelessWidget {
  const _Total({super.key, required this.label, required this.value, this.icon});

  final String label;
  final String value;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    if (icon case final icon?) {
      return Expanded(
        child: Tooltip(
          message: label,
          child: Semantics(
            label: '$label $value',
            excludeSemantics: true,
            child: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: .18), shape: BoxShape.circle),
                  child: Icon(icon, size: 16, color: Colors.white),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: CountingText(
                        value,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          height: 1.2,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Large amounts shrink instead of being cut off.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: CountingText(
              value,
              style: const TextStyle(color: Colors.white, fontSize: 19, height: 1.2, fontWeight: FontWeight.w700),
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(label, maxLines: 1, style: const TextStyle(color: Colors.white, fontSize: 12)),
          ),
        ],
      ),
    );
  }
}

/// Shows [value], such as "USD 1,234.50". When the number in it changes, it
/// counts from the old number to the new one, and briefly lifts and glows up
/// on a rise or dips on a fall. Text without a number just changes.
class CountingText extends StatefulWidget {
  const CountingText(this.value, {super.key, required this.style});

  final String value;
  final TextStyle style;

  @override
  State<CountingText> createState() => _CountingTextState();
}

class _CountingTextState extends State<CountingText> with SingleTickerProviderStateMixin {
  static final _number = RegExp(r'^(\D*?)(-?[\d,]*\.?\d+)(\D*)$');

  late final _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 550));
  late final _curve = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
  double _from = 0;
  double _to = 0;

  /// 1 on a rise, -1 on a fall.
  double _direction = 0;

  static double? _parse(String value) {
    final match = _number.firstMatch(value.trim());
    return match == null ? null : double.tryParse(match.group(2)!.replaceAll(',', ''));
  }

  @override
  void initState() {
    super.initState();
    _to = _from = _parse(widget.value) ?? 0;
    _controller.value = 1;
  }

  @override
  void didUpdateWidget(CountingText old) {
    super.didUpdateWidget(old);
    final before = _parse(old.value);
    final after = _parse(widget.value);
    if (before == null || after == null || before == after) return;
    _from = _from + (_to - _from) * _curve.value;
    _to = after;
    _direction = after > before ? 1 : -1;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _text(double number) {
    final match = _number.firstMatch(widget.value.trim());
    if (match == null) return widget.value;
    final digits = match.group(2)!;
    final dot = digits.indexOf('.');
    final decimals = dot == -1 ? 0 : digits.length - dot - 1;
    final pattern = '${digits.contains(',') ? '#,##0' : '0'}${decimals > 0 ? '.${'0' * decimals}' : ''}';
    return '${match.group(1)}${NumberFormat(pattern).format(number)}${match.group(3)}';
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _curve,
      builder: (context, _) {
        final t = _curve.value;
        final moving = _controller.isAnimating;
        // A small hop: up on a rise, down on a fall, back by the end.
        final hop = moving ? -_direction * 4 * (1 - t) * (t < .5 ? t * 2 : 1) : 0.0;
        final glow = moving ? (1 - t) : 0.0;
        return Transform.translate(
          offset: Offset(0, hop),
          child: Text(
            moving ? _text(_from + (_to - _from) * t) : widget.value,
            maxLines: 1,
            style: widget.style.copyWith(
              shadows: glow == 0
                  ? null
                  : [
                      Shadow(
                        color: Colors.white.withValues(alpha: .7 * glow),
                        blurRadius: 10 * glow,
                      ),
                    ],
            ),
          ),
        );
      },
    );
  }
}
