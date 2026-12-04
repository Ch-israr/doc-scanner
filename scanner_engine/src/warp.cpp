// Perspective correction: homography from the output rectangle to the source
// quad, sampled bilinearly.
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <utility>

#include "geometry.h"

namespace {

using se::Point;

constexpr int kMaxOutputSide = 4096;

bool read_quad(const se_quad* quad, Point (&p)[4]) {
  if (quad == nullptr) return false;
  for (int i = 0; i < 4; ++i)
    p[i] = {quad->points[2 * i], quad->points[2 * i + 1]};
  return se::is_convex_clockwise(p);
}

// Solves for h so that (u,v) maps to ((h0u+h1v+h2)/w, (h3u+h4v+h5)/w),
// w = h6u+h7v+1.
bool homography(const Point (&src)[4], const Point (&dst)[4], double (&h)[8]) {
  double m[8][9] = {};
  for (int i = 0; i < 4; ++i) {
    const double u = src[i].x, v = src[i].y, x = dst[i].x, y = dst[i].y;
    const double a[9] = {u, v, 1, 0, 0, 0, -u * x, -v * x, x};
    const double b[9] = {0, 0, 0, u, v, 1, -u * y, -v * y, y};
    std::copy(a, a + 9, m[2 * i]);
    std::copy(b, b + 9, m[2 * i + 1]);
  }
  for (int c = 0; c < 8; ++c) {
    int pivot = c;
    for (int r = c + 1; r < 8; ++r)
      if (std::fabs(m[r][c]) > std::fabs(m[pivot][c])) pivot = r;
    if (std::fabs(m[pivot][c]) < 1e-9) return false;
    std::swap_ranges(m[c], m[c] + 9, m[pivot]);
    for (int r = 0; r < 8; ++r) {
      if (r == c) continue;
      const double f = m[r][c] / m[c][c];
      for (int k = c; k < 9; ++k) m[r][k] -= f * m[c][k];
    }
  }
  for (int i = 0; i < 8; ++i) h[i] = m[i][8] / m[i][i];
  return true;
}

}  // namespace

extern "C" int32_t se_warp_size(const se_quad* quad, int32_t* out_width,
                                int32_t* out_height) {
  Point p[4];
  if (out_width == nullptr || out_height == nullptr || !read_quad(quad, p))
    return SE_ERROR_INVALID_ARGUMENT;
  float w = std::max(se::distance(p[0], p[1]), se::distance(p[3], p[2]));
  float h = std::max(se::distance(p[0], p[3]), se::distance(p[1], p[2]));
  const float scale = std::min(1.0f, kMaxOutputSide / std::max(w, h));
  if (!std::isfinite(w * h)) return SE_ERROR_INVALID_ARGUMENT;
  *out_width = std::max(1, int(std::lround(w * scale)));
  *out_height = std::max(1, int(std::lround(h * scale)));
  return SE_OK;
}

extern "C" int32_t se_warp_perspective(const se_engine* engine,
                                       const uint8_t* rgba, int32_t width,
                                       int32_t height, const se_quad* quad,
                                       uint8_t* out_rgba, int32_t out_width,
                                       int32_t out_height) {
  Point p[4];
  if (engine == nullptr || out_rgba == nullptr ||
      !se::valid_image(rgba, width, height) || !read_quad(quad, p) ||
      out_width < 1 || out_height < 1 || out_width > kMaxOutputSide ||
      out_height > kMaxOutputSide) {
    return SE_ERROR_INVALID_ARGUMENT;
  }
  for (const Point& q : p)
    if (q.x < 0 || q.y < 0 || q.x > width || q.y > height)
      return SE_ERROR_INVALID_ARGUMENT;
  const float w = float(out_width), h = float(out_height);
  const Point rect[4] = {{0, 0}, {w, 0}, {w, h}, {0, h}};
  double m[8];
  if (!homography(rect, p, m)) return SE_ERROR_INVALID_ARGUMENT;
  uint8_t* out = out_rgba;
  for (int y = 0; y < out_height; ++y) {
    for (int x = 0; x < out_width; ++x, out += 4) {
      const double u = x + 0.5, v = y + 0.5;
      const double d = m[6] * u + m[7] * v + 1;
      const double sx = std::clamp((m[0] * u + m[1] * v + m[2]) / d - 0.5, 0.0,
                                   width - 1.0);
      const double sy = std::clamp((m[3] * u + m[4] * v + m[5]) / d - 0.5, 0.0,
                                   height - 1.0);
      const int x0 = int(sx), y0 = int(sy);
      const int x1 = std::min(x0 + 1, width - 1);
      const int y1 = std::min(y0 + 1, height - 1);
      const double fx = sx - x0, fy = sy - y0;
      for (int c = 0; c < 4; ++c) {
        const auto at = [&](int ix, int iy) {
          return double(rgba[(size_t(iy) * width + ix) * 4 + c]);
        };
        const double top = at(x0, y0) * (1 - fx) + at(x1, y0) * fx;
        const double bottom = at(x0, y1) * (1 - fx) + at(x1, y1) * fx;
        out[c] = uint8_t(top * (1 - fy) + bottom * fy + 0.5);
      }
    }
  }
  return SE_OK;
}
