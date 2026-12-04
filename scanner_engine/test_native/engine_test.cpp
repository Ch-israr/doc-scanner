// Host-side test of the C ABI that needs only a C++ compiler.
#include <cmath>
#include <cstdio>
#include <cstring>
#include <vector>

#include "scanner_engine.h"

#define CHECK(x)                                   \
  do {                                             \
    if (!(x)) {                                    \
      std::printf("FAIL line %d: %s\n", __LINE__, #x); \
      return 1;                                    \
    }                                              \
  } while (0)

int main() {
  CHECK(std::strcmp(se_version(), "0.2.0") == 0);
  CHECK(se_engine_create(nullptr) == SE_ERROR_INVALID_ARGUMENT);
  se_engine* engine = nullptr;
  CHECK(se_engine_create(&engine) == SE_OK && engine != nullptr);
  int32_t value = 0;
  CHECK(se_engine_self_test(engine, &value) == SE_OK && value == 42);
  CHECK(se_engine_self_test(engine, nullptr) == SE_ERROR_INVALID_ARGUMENT);
  CHECK(se_engine_self_test(nullptr, &value) == SE_ERROR_INVALID_ARGUMENT);
  // A bright axis-aligned page on a dark background.
  const int w = 640, h = 480;
  std::vector<uint8_t> image(w * h * 4, 40);
  for (int y = 60; y < 420; ++y)
    for (int x = 170; x < 470; ++x)
      std::memset(&image[(y * w + x) * 4], 230, 4);
  se_quad quad;
  float confidence = 0;
  CHECK(se_detect_document(engine, image.data(), w, h, &quad, &confidence) ==
        SE_OK);
  const float expected[8] = {170, 60, 470, 60, 470, 420, 170, 420};
  for (int i = 0; i < 8; ++i)
    CHECK(std::fabs(quad.points[i] - expected[i]) < 5);

  int32_t out_w = 0, out_h = 0;
  CHECK(se_warp_size(&quad, &out_w, &out_h) == SE_OK);
  std::vector<uint8_t> out(size_t(out_w) * out_h * 4);
  CHECK(se_warp_perspective(engine, image.data(), w, h, &quad, out.data(),
                            out_w, out_h) == SE_OK);
  CHECK(out[(size_t(out_h / 2) * out_w + out_w / 2) * 4] == 230);

  const se_quad crossed = {{170, 60, 470, 420, 470, 60, 170, 420}};
  CHECK(se_warp_size(&crossed, &out_w, &out_h) == SE_ERROR_INVALID_ARGUMENT);
  const se_quad outside = {{-50, 60, 470, 60, 470, 420, 170, 420}};
  CHECK(se_warp_perspective(engine, image.data(), w, h, &outside, out.data(),
                            10, 10) == SE_ERROR_INVALID_ARGUMENT);

  std::vector<uint8_t> blank(w * h * 4, 128);
  CHECK(se_detect_document(engine, blank.data(), w, h, &quad, &confidence) ==
        SE_NOT_FOUND);
  CHECK(se_detect_document(engine, nullptr, w, h, &quad, &confidence) ==
        SE_ERROR_INVALID_ARGUMENT);

  CHECK(se_engine_destroy(engine) == SE_OK);
  CHECK(se_engine_destroy(nullptr) == SE_ERROR_INVALID_ARGUMENT);
  std::puts("native tests passed");
  return 0;
}
