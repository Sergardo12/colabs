import 'package:flutter/material.dart';

class CenterPin extends StatelessWidget {
  final Color color;
  final double size;

  const CenterPin({super.key, required this.color, this.size = 44});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _CenterPinPainter(color: color)),
    );
  }
}

class _CenterPinPainter extends CustomPainter {
  final Color color;

  const _CenterPinPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final center = Offset(size.width / 2, size.height * 0.36);
    final radius = size.width * 0.28;
    final tip = Offset(size.width / 2, size.height);

    final path = Path()
      ..moveTo(tip.dx, tip.dy)
      ..quadraticBezierTo(size.width * 0.18, size.height * 0.62, size.width * 0.18, center.dy)
      ..arcToPoint(
        Offset(size.width * 0.82, center.dy),
        radius: Radius.circular(radius),
        clockwise: true,
      )
      ..quadraticBezierTo(size.width * 0.82, size.height * 0.62, tip.dx, tip.dy)
      ..close();

    canvas.drawPath(path, paint);
    canvas.drawCircle(center, radius * 0.38, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _CenterPinPainter oldDelegate) => oldDelegate.color != color;
}
