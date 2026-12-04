import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/page_quad.dart';
import '../../services/page_processing_service.dart';

/// Shows the photo with four draggable corner handles.
class CornerEditor extends StatelessWidget {
  const CornerEditor({
    super.key,
    required this.page,
    required this.quad,
    required this.onMove,
  });

  final LoadedPage page;
  final PageQuad quad;

  /// Reports a drag in image pixels.
  final void Function(int index, Offset delta) onMove;

  static const _handle = 48.0;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return LayoutBuilder(
      builder: (context, constraints) {
        // The margin keeps handles on the image border fully touchable.
        const margin = _handle / 2;
        final scale = math.max(
          0.0001,
          math.min(
            (constraints.maxWidth - 2 * margin) / page.width,
            (constraints.maxHeight - 2 * margin) / page.height,
          ),
        );
        final size = Size(page.width * scale, page.height * scale);
        final origin = Offset(
          (constraints.maxWidth - size.width) / 2,
          (constraints.maxHeight - size.height) / 2,
        );
        final points = [for (final p in quad) origin + p * scale];
        return Stack(
          children: [
            Positioned.fromRect(
              rect: origin & size,
              child: RawImage(image: page.preview, fit: BoxFit.fill),
            ),
            Positioned.fill(
              child: CustomPaint(painter: _OutlinePainter(points, color)),
            ),
            for (var i = 0; i < points.length; i++)
              Positioned(
                left: points[i].dx - _handle / 2,
                top: points[i].dy - _handle / 2,
                width: _handle,
                height: _handle,
                child: GestureDetector(
                  key: ValueKey('corner-$i'),
                  behavior: HitTestBehavior.opaque,
                  onPanUpdate: (details) => onMove(i, details.delta / scale),
                  child: Center(
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: color,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _OutlinePainter extends CustomPainter {
  const _OutlinePainter(this.points, this.color);

  final List<Offset> points;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()..addPolygon(points, true),
      Paint()
        ..color = color
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(_OutlinePainter oldDelegate) =>
      oldDelegate.points != points || oldDelegate.color != color;
}
