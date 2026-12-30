import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Shared preview-space geometry: the visible frame and the native scan
/// window must have exactly the same bounds.
Rect scanFrameRect(Size size) {
  final width = math.min(size.width * .86, 460.0);
  return Rect.fromCenter(
    center: Offset(size.width / 2, size.height * .47),
    width: width,
    height: math.min(width * .72, size.height * .55),
  );
}

/// Aiming box with a beam that sweeps from top to bottom over the camera.
class ScanFrameOverlay extends StatefulWidget {
  const ScanFrameOverlay({super.key, this.found = false});

  /// A barcode was just read: the box turns green and the beam stops showing.
  final bool found;

  @override
  State<ScanFrameOverlay> createState() => _ScanFrameOverlayState();
}

class _ScanFrameOverlayState extends State<ScanFrameOverlay> with SingleTickerProviderStateMixin {
  late final _beam = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200), value: .5);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _beam.value = .5;
    } else if (!_beam.isAnimating) {
      _beam.repeat();
    }
  }

  @override
  void dispose() {
    _beam.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final box = scanFrameRect(constraints.biggest);
        return Stack(
          children: [
            Positioned.fill(
              child: RepaintBoundary(child: CustomPaint(painter: _ScanFramePainter(box, _beam, found: widget.found))),
            ),
            Positioned(
              top: box.bottom + 16,
              left: 24,
              right: 24,
              child: Text(
                widget.found ? 'Barcode read' : 'Line up the barcode inside the box',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ScanFramePainter extends CustomPainter {
  _ScanFramePainter(this.box, this.beam, {required this.found}) : super(repaint: beam);

  static const _radius = 20.0;
  static const _corner = 34.0;
  static const _beamColor = Color(0xFFFF3B4E);
  static const _foundColor = Color(0xFF34D17F);

  final Rect box;
  final Animation<double> beam;
  final bool found;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = RRect.fromRectAndRadius(box, const Radius.circular(_radius));
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addRRect(frame),
      Paint()..color = const Color(0xA6000000),
    );
    canvas.drawRRect(
      frame,
      Paint()
        ..color = const Color(0x8CFFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    if (found) {
      canvas.drawRRect(frame, Paint()..color = _foundColor.withValues(alpha: .25));
    } else {
      _paintBeam(canvas, frame);
    }
    _paintCorners(canvas);
  }

  void _paintBeam(Canvas canvas, RRect frame) {
    final t = beam.value;
    final y = box.top + box.height * t;
    // Fades at both ends, so the jump back to the top does not show.
    final strength = (math.min(t, 1 - t) / .1).clamp(0.0, 1.0);
    final trail = Rect.fromLTRB(box.left, y - box.height * .3, box.right, y);
    canvas
      ..save()
      ..clipRRect(frame)
      ..drawRect(
        trail,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_beamColor.withValues(alpha: 0), _beamColor.withValues(alpha: .45 * strength)],
          ).createShader(trail),
      )
      ..drawLine(
        Offset(box.left + 10, y),
        Offset(box.right - 10, y),
        Paint()
          ..color = _beamColor.withValues(alpha: strength)
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      )
      ..restore();
  }

  void _paintCorners(Canvas canvas) {
    final paint = Paint()
      ..color = found ? _foundColor : Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    const r = Radius.circular(_radius);
    canvas
      ..drawPath(
        Path()
          ..moveTo(box.left, box.top + _corner)
          ..lineTo(box.left, box.top + _radius)
          ..arcToPoint(Offset(box.left + _radius, box.top), radius: r)
          ..lineTo(box.left + _corner, box.top),
        paint,
      )
      ..drawPath(
        Path()
          ..moveTo(box.right - _corner, box.top)
          ..lineTo(box.right - _radius, box.top)
          ..arcToPoint(Offset(box.right, box.top + _radius), radius: r)
          ..lineTo(box.right, box.top + _corner),
        paint,
      )
      ..drawPath(
        Path()
          ..moveTo(box.right, box.bottom - _corner)
          ..lineTo(box.right, box.bottom - _radius)
          ..arcToPoint(Offset(box.right - _radius, box.bottom), radius: r)
          ..lineTo(box.right - _corner, box.bottom),
        paint,
      )
      ..drawPath(
        Path()
          ..moveTo(box.left + _corner, box.bottom)
          ..lineTo(box.left + _radius, box.bottom)
          ..arcToPoint(Offset(box.left, box.bottom - _radius), radius: r)
          ..lineTo(box.left, box.bottom - _corner),
        paint,
      );
  }

  @override
  bool shouldRepaint(_ScanFramePainter old) => old.box != box || old.beam != beam || old.found != found;
}
