import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../app/theme/app_theme.dart';
import '../domain/stock_history.dart';

/// Colours of the timeline, checked for colour blindness on both surfaces.
class TimelineColors {
  const TimelineColors({required this.balance, required this.stockIn, required this.stockOut});

  factory TimelineColors.of(BuildContext context) => Theme.of(context).brightness == Brightness.dark
      ? const TimelineColors(balance: Color(0xFF8A8FFF), stockIn: Color(0xFF1FA56B), stockOut: Color(0xFFD9772B))
      : const TimelineColors(balance: Color(0xFF4F46E5), stockIn: Color(0xFF0F9960), stockOut: Color(0xFFD2660A));

  final Color balance;
  final Color stockIn;
  final Color stockOut;
}

/// The balance as a step line over the stock that came in (bars up from 0) and
/// went out (bars down from 0), all on one quantity scale. Tapping a slot
/// selects it; tapping it again clears the selection.
class StockTimelineChart extends StatelessWidget {
  const StockTimelineChart({
    super.key,
    required this.timeline,
    required this.selected,
    required this.onSelect,
    this.minimum = 0,
    this.height = 190,
  });

  final StockTimeline timeline;
  final int? selected;
  final ValueChanged<int?> onSelect;

  /// Drawn as a dashed line when above zero.
  final int minimum;
  final double height;

  static const _axisWidth = 30.0;

  @override
  Widget build(BuildContext context) {
    final slots = timeline.slots;
    final last = slots.last;
    return Semantics(
      label:
          'Stock timeline, ${timeline.label}. Opened at ${slots.first.open}, ${timeline.total.stockIn} in, '
          '${timeline.total.stockOut} out, balance ${last.balance}.',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final plotWidth = constraints.maxWidth - _axisWidth;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (details) {
              final x = details.localPosition.dx - _axisWidth;
              if (x < 0) return;
              final index = (x / plotWidth * slots.length).floor().clamp(0, slots.length - 1);
              onSelect(index == selected ? null : index);
            },
            child: CustomPaint(
              size: Size(constraints.maxWidth, height),
              painter: _TimelinePainter(
                slots: slots,
                selected: selected,
                minimum: minimum,
                colors: TimelineColors.of(context),
                tokens: context.tokens,
                textScaler: MediaQuery.textScalerOf(context),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _TimelinePainter extends CustomPainter {
  _TimelinePainter({
    required this.slots,
    required this.selected,
    required this.minimum,
    required this.colors,
    required this.tokens,
    required this.textScaler,
  });

  final List<StockSlot> slots;
  final int? selected;
  final int minimum;
  final TimelineColors colors;
  final AppTokens tokens;
  final TextScaler textScaler;

  static const _left = StockTimelineChart._axisWidth;
  static const _top = 8.0;
  static const _bottom = 22.0;

  @override
  void paint(Canvas canvas, Size size) {
    final plot = Rect.fromLTRB(_left, _top, size.width - 4, size.height - _bottom);
    final scale = _Scale.of(slots, minimum);
    double y(num v) => plot.bottom - (v - scale.low) / (scale.high - scale.low) * plot.height;
    final width = plot.width / slots.length;
    double centre(int i) => plot.left + width * (i + .5);

    if (selected case final i?) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(plot.left + width * i, plot.top - 4, width, plot.height + 8),
          const Radius.circular(6),
        ),
        Paint()..color = tokens.tint,
      );
    }

    // Grid and axis labels.
    for (var v = scale.low; v <= scale.high; v += scale.step) {
      canvas.drawLine(
        Offset(plot.left, y(v)),
        Offset(plot.right, y(v)),
        Paint()
          ..color = v == 0 ? tokens.muted.withValues(alpha: .45) : tokens.border
          ..strokeWidth = 1,
      );
      _text(canvas, v == 0 ? '0' : (v < 0 ? '−${-v}' : '$v'), Offset(_left - 6, y(v)), align: 1);
    }

    // In bars up from zero, out bars down from it.
    final bar = math.min(14.0, math.max(3.0, width * .55));
    for (final (i, slot) in slots.indexed) {
      void column(int qty, Color color, {required bool up}) {
        if (qty <= 0) return;
        final edge = y(up ? qty : -qty);
        final rect = Rect.fromLTRB(
          centre(i) - bar / 2,
          up ? edge : y(0) + 1,
          centre(i) + bar / 2,
          up ? y(0) - 1 : edge,
        );
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            rect,
            topLeft: up ? const Radius.circular(3) : Radius.zero,
            topRight: up ? const Radius.circular(3) : Radius.zero,
            bottomLeft: up ? Radius.zero : const Radius.circular(3),
            bottomRight: up ? Radius.zero : const Radius.circular(3),
          ),
          Paint()..color = color,
        );
      }

      column(slot.stockIn, colors.stockIn, up: true);
      column(slot.stockOut, colors.stockOut, up: false);
    }

    if (minimum > 0) {
      final my = y(minimum);
      final dash = Paint()
        ..color = tokens.muted
        ..strokeWidth = 1.2;
      for (var x = plot.left; x < plot.right; x += 7) {
        canvas.drawLine(Offset(x, my), Offset(math.min(x + 4, plot.right), my), dash);
      }
      _text(canvas, 'Minimum $minimum', Offset(plot.left + 4, my - 9), color: tokens.muted);
    }

    // The balance steps where the stock moved.
    final line = Path()..moveTo(plot.left, y(slots.first.open));
    for (final (i, slot) in slots.indexed) {
      line
        ..lineTo(centre(i), y(slot.open))
        ..lineTo(centre(i), y(slot.balance));
    }
    line.lineTo(plot.right, y(slots.last.balance));
    final area = Path.from(line)
      ..lineTo(plot.right, y(0))
      ..lineTo(plot.left, y(0))
      ..close();
    canvas.drawPath(area, Paint()..color = colors.balance.withValues(alpha: .07));
    for (final (width, color) in [(5.0, tokens.surface), (2.0, colors.balance)]) {
      canvas.drawPath(
        line,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeJoin = StrokeJoin.round
          ..color = color,
      );
    }

    // Where the period opened.
    final start = Offset(plot.left, y(slots.first.open));
    canvas.drawCircle(start, 4.5, Paint()..color = tokens.surface);
    canvas.drawCircle(
      start,
      4,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = colors.balance,
    );
    if (selected case final i?) {
      final point = Offset(centre(i), y(slots[i].balance));
      canvas.drawCircle(point, 5.5, Paint()..color = tokens.surface);
      canvas.drawCircle(point, 4, Paint()..color = colors.balance);
    }

    // Dates under the plot, as many as fit.
    final every = math.max(1, (slots.length / math.max(1, plot.width ~/ 64)).ceil());
    for (var i = 0; i < slots.length; i += every) {
      _text(canvas, slots[i].tick, Offset(centre(i), size.height - _bottom / 2 + 2), align: 0);
    }
  }

  /// [align] -1 starts at [at], 0 centres on it, 1 ends at it.
  void _text(Canvas canvas, String text, Offset at, {int align = -1, Color? color}) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: color ?? tokens.muted, fontSize: 10.5, fontFamily: 'Inter'),
      ),
      textDirection: TextDirection.ltr,
      textScaler: textScaler.clamp(maxScaleFactor: 1.3),
    )..layout();
    painter.paint(canvas, Offset(at.dx - painter.width * (align + 1) / 2, at.dy - painter.height / 2));
  }

  @override
  bool shouldRepaint(_TimelinePainter old) =>
      old.slots != slots || old.selected != selected || old.minimum != minimum || old.tokens != tokens;
}

/// Round numbers that hold every balance, bar and the minimum.
class _Scale {
  const _Scale(this.low, this.high, this.step);

  factory _Scale.of(List<StockSlot> slots, int minimum) {
    var high = minimum;
    var low = 0;
    for (final s in slots) {
      high = [high, s.open, s.balance, s.stockIn].reduce(math.max);
      low = [low, s.open, s.balance, -s.stockOut].reduce(math.min);
    }
    if (high == low) high = low + 4;
    final rough = math.max(1.0, (high - low) / 4);
    final magnitude = math.pow(10, (math.log(rough) / math.ln10).floor()).toInt();
    final step = [1, 2, 5, 10].map((m) => m * magnitude).firstWhere((s) => s >= rough, orElse: () => 10 * magnitude);
    return _Scale((low / step).floor() * step, (high / step).ceil() * step, math.max(1, step));
  }

  final int low;
  final int high;
  final int step;
}
