import 'package:flutter/material.dart';

/// Static corner brackets that help the user frame a page.
///
/// This is decoration only. It does not detect anything and its geometry must
/// never be treated as document corners.
class FramingGuide extends StatelessWidget {
  const FramingGuide({super.key});

  @override
  Widget build(BuildContext context) {
    return const IgnorePointer(
      child: CustomPaint(
        painter: _CornerPainter(),
        child: Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: EdgeInsets.all(8),
            child: Text(
              'Framing guide only. Detection runs after capture.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                backgroundColor: Colors.black54,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CornerPainter extends CustomPainter {
  const _CornerPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final frame = (Offset.zero & size).deflate(size.shortestSide * 0.1);
    final arm = size.shortestSide * 0.1;
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    for (final (corner, dx, dy) in [
      (frame.topLeft, 1.0, 1.0),
      (frame.topRight, -1.0, 1.0),
      (frame.bottomLeft, 1.0, -1.0),
      (frame.bottomRight, -1.0, -1.0),
    ]) {
      canvas.drawPath(
        Path()
          ..moveTo(corner.dx + arm * dx, corner.dy)
          ..lineTo(corner.dx, corner.dy)
          ..lineTo(corner.dx, corner.dy + arm * dy),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_CornerPainter oldDelegate) => false;
}
