import 'package:flutter/material.dart';
import '../../../../core/services/biometric_authenticator.dart';

/// A face in a scan frame for Face ID, otherwise a fingerprint.
class BiometricIcon extends StatelessWidget {
  const BiometricIcon({super.key, required this.kind, this.size = 24, required this.color});

  final BiometricKind kind;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (kind != BiometricKind.faceId) return Icon(Icons.fingerprint_rounded, size: size, color: color);
    return CustomPaint(size: Size.square(size), painter: _FacePainter(color));
  }
}

/// Drawn on a 24 by 24 grid; Material has no such icon.
class _FacePainter extends CustomPainter {
  const _FacePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    const corner = Radius.circular(2.5);
    final path = Path()
      ..moveTo(3, 8)
      ..lineTo(3, 5.5)
      ..arcToPoint(const Offset(5.5, 3), radius: corner)
      ..lineTo(8, 3)
      ..moveTo(16, 3)
      ..lineTo(18.5, 3)
      ..arcToPoint(const Offset(21, 5.5), radius: corner)
      ..lineTo(21, 8)
      ..moveTo(21, 16)
      ..lineTo(21, 18.5)
      ..arcToPoint(const Offset(18.5, 21), radius: corner)
      ..lineTo(16, 21)
      ..moveTo(8, 21)
      ..lineTo(5.5, 21)
      ..arcToPoint(const Offset(3, 18.5), radius: corner)
      ..lineTo(3, 16)
      // Eyes, nose and mouth.
      ..moveTo(8.5, 9)
      ..lineTo(8.5, 10.2)
      ..moveTo(15.5, 9)
      ..lineTo(15.5, 10.2)
      ..moveTo(12, 9)
      ..lineTo(12, 12.6)
      ..lineTo(11, 12.6)
      ..moveTo(8.8, 15.6)
      ..quadraticBezierTo(12, 18, 15.2, 15.6);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_FacePainter old) => old.color != color;
}
