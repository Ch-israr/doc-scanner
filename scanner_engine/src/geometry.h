#ifndef SCANNER_ENGINE_GEOMETRY_H_
#define SCANNER_ENGINE_GEOMETRY_H_

#include <cmath>

#include "scanner_engine.h"

namespace se {

struct Point {
  float x, y;
};

inline float distance(Point a, Point b) {
  return std::hypot(a.x - b.x, a.y - b.y);
}

// True for a finite, convex, clockwise (in image coordinates) quad whose
// interior angles are all clearly away from 0 and 180 degrees.
inline bool is_convex_clockwise(const Point (&p)[4]) {
  for (int i = 0; i < 4; ++i) {
    const Point a = p[i], b = p[(i + 1) % 4], c = p[(i + 2) % 4];
    const float cross =
        (b.x - a.x) * (c.y - b.y) - (b.y - a.y) * (c.x - b.x);
    const float lengths = distance(a, b) * distance(b, c);
    if (!std::isfinite(cross) || !(lengths > 1.0f) || cross / lengths < 0.2f) {
      return false;
    }
  }
  return true;
}

inline bool valid_image(const void* rgba, int width, int height) {
  return rgba != nullptr && width >= 16 && height >= 16 && width <= 16384 &&
         height <= 16384;
}

}  // namespace se

#endif
