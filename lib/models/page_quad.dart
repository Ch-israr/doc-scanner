import 'dart:ui';

/// Page corners in image pixels, clockwise from the top-left.
typedef PageQuad = List<Offset>;

PageQuad fullImageQuad(double width, double height, {double inset = 0}) {
  final dx = width * inset, dy = height * inset;
  return [
    Offset(dx, dy),
    Offset(width - dx, dy),
    Offset(width - dx, height - dy),
    Offset(dx, height - dy),
  ];
}

/// Mirrors the native engine's rule for a quad it can flatten.
bool isUsableQuad(PageQuad q) {
  if (q.length != 4) return false;
  for (var i = 0; i < 4; i++) {
    final ab = q[(i + 1) % 4] - q[i];
    final bc = q[(i + 2) % 4] - q[(i + 1) % 4];
    final lengths = ab.distance * bc.distance;
    if (lengths <= 1 || (ab.dx * bc.dy - ab.dy * bc.dx) / lengths < 0.2) {
      return false;
    }
  }
  return true;
}
