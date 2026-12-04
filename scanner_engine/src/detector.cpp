// Page detection: downscale, gradient edges, Hough lines, then score every
// quad formed by two roughly parallel line pairs by how much of its outline
// is really backed by edges.
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <new>
#include <vector>

#include "geometry.h"

namespace {

using se::Point;

constexpr float kPi = 3.14159265358979f;
constexpr int kWorkSide = 480;
constexpr int kAngles = 180;
constexpr int kMaxLines = 24;
constexpr float kMinGradient = 40.0f;  // Sobel magnitude on 0..255 input.
constexpr float kMinSideSupport = 0.55f;
constexpr float kMinMeanSupport = 0.70f;
constexpr float kMinAreaFraction = 0.12f;

struct Gray {
  int w, h;
  std::vector<float> v;
  float at(int x, int y) const { return v[y * w + x]; }
};

Gray downscale(const uint8_t* rgba, int width, int height) {
  const float scale =
      std::min(1.0f, float(kWorkSide) / std::max(width, height));
  Gray g{std::max(8, int(width * scale)), std::max(8, int(height * scale)), {}};
  g.v.resize(size_t(g.w) * g.h);
  for (int y = 0; y < g.h; ++y) {
    const int y0 = int(int64_t(y) * height / g.h);
    const int y1 = std::max(y0 + 1, int(int64_t(y + 1) * height / g.h));
    for (int x = 0; x < g.w; ++x) {
      const int x0 = int(int64_t(x) * width / g.w);
      const int x1 = std::max(x0 + 1, int(int64_t(x + 1) * width / g.w));
      uint64_t sum = 0;
      for (int sy = y0; sy < y1; ++sy) {
        const uint8_t* p = rgba + (size_t(sy) * width + x0) * 4;
        for (int sx = x0; sx < x1; ++sx, p += 4) {
          sum += 77 * p[0] + 150 * p[1] + 29 * p[2];
        }
      }
      g.v[y * g.w + x] = float(sum) / (256.0f * (x1 - x0) * (y1 - y0));
    }
  }
  return g;
}

Gray blur(const Gray& in) {
  static const float k[5] = {1 / 16.f, 4 / 16.f, 6 / 16.f, 4 / 16.f, 1 / 16.f};
  Gray tmp = in, out = in;
  for (int y = 0; y < in.h; ++y)
    for (int x = 0; x < in.w; ++x) {
      float s = 0;
      for (int i = -2; i <= 2; ++i)
        s += k[i + 2] * in.at(std::clamp(x + i, 0, in.w - 1), y);
      tmp.v[y * in.w + x] = s;
    }
  for (int y = 0; y < in.h; ++y)
    for (int x = 0; x < in.w; ++x) {
      float s = 0;
      for (int i = -2; i <= 2; ++i)
        s += k[i + 2] * tmp.at(x, std::clamp(y + i, 0, in.h - 1));
      out.v[y * in.w + x] = s;
    }
  return out;
}

struct Edge {
  int x, y;
  float angle;  // Gradient direction in [0, pi).
};

// Thinned edge pixels (non-maximum suppression along the gradient).
std::vector<Edge> find_edges(const Gray& g) {
  std::vector<float> gx(g.v.size()), gy(g.v.size()), mag(g.v.size());
  for (int y = 1; y < g.h - 1; ++y)
    for (int x = 1; x < g.w - 1; ++x) {
      const int i = y * g.w + x;
      gx[i] = g.at(x + 1, y - 1) + 2 * g.at(x + 1, y) + g.at(x + 1, y + 1) -
              g.at(x - 1, y - 1) - 2 * g.at(x - 1, y) - g.at(x - 1, y + 1);
      gy[i] = g.at(x - 1, y + 1) + 2 * g.at(x, y + 1) + g.at(x + 1, y + 1) -
              g.at(x - 1, y - 1) - 2 * g.at(x, y - 1) - g.at(x + 1, y - 1);
      mag[i] = std::hypot(gx[i], gy[i]);
    }
  std::vector<Edge> edges;
  for (int y = 2; y < g.h - 2; ++y)
    for (int x = 2; x < g.w - 2; ++x) {
      const int i = y * g.w + x;
      if (mag[i] < kMinGradient) continue;
      const int dx = int(std::lround(gx[i] / mag[i]));
      const int dy = int(std::lround(gy[i] / mag[i]));
      const int step = dy * g.w + dx;
      if (mag[i] < mag[i + step] || mag[i] <= mag[i - step]) continue;
      float a = std::atan2(gy[i], gx[i]);
      if (a < 0) a += kPi;
      if (a >= kPi) a -= kPi;
      edges.push_back({x, y, a});
    }
  return edges;
}

struct Line {
  int theta;  // Normal direction in degrees, [0, 180).
  float rho;
};

int angle_gap(int a, int b) {
  const int d = std::abs(a - b) % 180;
  return std::min(d, 180 - d);
}

std::vector<Line> find_lines(const Gray& g, const std::vector<Edge>& edges) {
  const int diag = int(std::ceil(std::hypot(float(g.w), float(g.h))));
  const int bins = 2 * diag + 1;
  std::vector<int> acc(size_t(kAngles) * bins, 0);
  float cs[kAngles], sn[kAngles];
  for (int t = 0; t < kAngles; ++t) {
    cs[t] = std::cos(t * kPi / 180);
    sn[t] = std::sin(t * kPi / 180);
  }
  for (const Edge& e : edges) {
    const int centre = int(e.angle * 180 / kPi);
    for (int d = -6; d <= 6; ++d) {
      const int t = (centre + d + kAngles) % kAngles;
      const int r = int(std::lround(e.x * cs[t] + e.y * sn[t])) + diag;
      ++acc[size_t(t) * bins + r];
    }
  }
  const int min_votes = std::min(g.w, g.h) / 8;
  std::vector<std::pair<int, int>> peaks;  // votes, index
  for (int i = 0; i < int(acc.size()); ++i)
    if (acc[i] >= min_votes) peaks.push_back({acc[i], i});
  std::sort(peaks.rbegin(), peaks.rend());
  std::vector<Line> lines;
  for (const auto& peak : peaks) {
    const Line c{peak.second / bins, float(peak.second % bins - diag)};
    bool duplicate = false;
    for (const Line& l : lines) {
      if (angle_gap(l.theta, c.theta) > 10) continue;
      // Across the 0/180 wrap the same line has the opposite rho.
      const float rho = std::abs(l.theta - c.theta) > 90 ? -c.rho : c.rho;
      if (std::fabs(l.rho - rho) < 12) {
        duplicate = true;
        break;
      }
    }
    if (!duplicate) lines.push_back(c);
    if (int(lines.size()) == kMaxLines) break;
  }
  return lines;
}

bool intersect(const Line& a, const Line& b, Point* out) {
  const float ta = a.theta * kPi / 180, tb = b.theta * kPi / 180;
  const float det = std::sin(tb - ta);
  if (std::fabs(det) < 0.3f) return false;
  out->x = (a.rho * std::sin(tb) - b.rho * std::sin(ta)) / det;
  out->y = (b.rho * std::cos(ta) - a.rho * std::cos(tb)) / det;
  return true;
}

// Fraction of the segment that has a matching edge within two pixels.
float side_support(const std::vector<float>& map, int w, int h, Point a,
                   Point b) {
  const float length = se::distance(a, b);
  const int samples = std::max(8, int(length / 2));
  const float nx = -(b.y - a.y) / length, ny = (b.x - a.x) / length;
  float normal = std::atan2(ny, nx);
  if (normal < 0) normal += kPi;
  int hits = 0;
  for (int i = 0; i < samples; ++i) {
    const float t = (i + 0.5f) / samples;
    for (int o = -2; o <= 2; ++o) {
      const int x = int(std::lround(a.x + (b.x - a.x) * t + nx * o));
      const int y = int(std::lround(a.y + (b.y - a.y) * t + ny * o));
      if (x < 0 || y < 0 || x >= w || y >= h || map[y * w + x] < 0) continue;
      float d = std::fabs(map[y * w + x] - normal);
      d = std::min(d, kPi - d);
      if (d < 0.26f) {
        ++hits;
        break;
      }
    }
  }
  return float(hits) / samples;
}

void order_clockwise(Point (&p)[4]) {
  const float cx = (p[0].x + p[1].x + p[2].x + p[3].x) / 4;
  const float cy = (p[0].y + p[1].y + p[2].y + p[3].y) / 4;
  std::sort(p, p + 4, [&](Point a, Point b) {
    return std::atan2(a.y - cy, a.x - cx) < std::atan2(b.y - cy, b.x - cx);
  });
  std::rotate(p, std::min_element(p, p + 4, [](Point a, Point b) {
                return a.x + a.y < b.x + b.y;
              }),
              p + 4);
}

bool detect(const uint8_t* rgba, int width, int height, se_quad* out,
            float* confidence) {
  const Gray g = blur(downscale(rgba, width, height));
  const std::vector<Edge> edges = find_edges(g);
  const std::vector<Line> lines = find_lines(g, edges);
  std::vector<float> map(g.v.size(), -1.0f);
  for (const Edge& e : edges) map[e.y * g.w + e.x] = e.angle;

  std::vector<std::pair<int, int>> pairs;
  for (int i = 0; i < int(lines.size()); ++i)
    for (int j = i + 1; j < int(lines.size()); ++j)
      if (angle_gap(lines[i].theta, lines[j].theta) <= 35)
        pairs.push_back({i, j});

  float best_score = 0;
  for (size_t m = 0; m < pairs.size(); ++m) {
    for (size_t n = m + 1; n < pairs.size(); ++n) {
      const Line& a = lines[pairs[m].first];
      const Line& b = lines[pairs[m].second];
      const Line& c = lines[pairs[n].first];
      const Line& d = lines[pairs[n].second];
      if (angle_gap(a.theta, c.theta) < 45) continue;
      Point p[4];
      if (!intersect(a, c, &p[0]) || !intersect(a, d, &p[1]) ||
          !intersect(b, d, &p[2]) || !intersect(b, c, &p[3]))
        continue;
      bool inside = true;
      for (const Point& q : p)
        inside = inside && q.x >= -4 && q.y >= -4 && q.x <= g.w + 3 &&
                 q.y <= g.h + 3;
      if (!inside) continue;
      order_clockwise(p);
      if (!se::is_convex_clockwise(p)) continue;
      float area = 0;
      for (int i = 0; i < 4; ++i)
        area += p[i].x * p[(i + 1) % 4].y - p[(i + 1) % 4].x * p[i].y;
      const float fraction = area / 2 / (float(g.w) * g.h);
      if (fraction < kMinAreaFraction) continue;
      float total = 0, weakest = 1;
      for (int i = 0; i < 4 && weakest >= kMinSideSupport; ++i) {
        const float s = side_support(map, g.w, g.h, p[i], p[(i + 1) % 4]);
        total += s;
        weakest = std::min(weakest, s);
      }
      const float mean = total / 4;
      if (weakest < kMinSideSupport || mean < kMinMeanSupport) continue;
      // Prefer well supported outlines, then larger ones (page over a box
      // printed on it).
      const float score = mean * mean * mean * std::sqrt(fraction);
      if (score <= best_score) continue;
      best_score = score;
      *confidence = mean;
      const float sx = float(width) / g.w, sy = float(height) / g.h;
      for (int i = 0; i < 4; ++i) {
        out->points[2 * i] = std::clamp((p[i].x + 0.5f) * sx, 0.0f,
                                        float(width));
        out->points[2 * i + 1] = std::clamp((p[i].y + 0.5f) * sy, 0.0f,
                                            float(height));
      }
    }
  }
  return best_score > 0;
}

}  // namespace

extern "C" int32_t se_detect_document(const se_engine* engine,
                                      const uint8_t* rgba, int32_t width,
                                      int32_t height, se_quad* out_quad,
                                      float* out_confidence) {
  if (engine == nullptr || out_quad == nullptr || out_confidence == nullptr ||
      !se::valid_image(rgba, width, height)) {
    return SE_ERROR_INVALID_ARGUMENT;
  }
  *out_quad = se_quad{};
  *out_confidence = 0;
  try {
    return detect(rgba, width, height, out_quad, out_confidence) ? SE_OK
                                                                 : SE_NOT_FOUND;
  } catch (const std::bad_alloc&) {
    return SE_ERROR_OUT_OF_MEMORY;
  } catch (...) {
    return SE_ERROR_INTERNAL;
  }
}
